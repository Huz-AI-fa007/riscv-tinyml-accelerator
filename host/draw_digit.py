"""Draw a digit with the mouse, send it to the Basys 3 over USB-UART, show what the board answers.

Setup (once):   pip install pyserial numpy
Run:            python draw_digit.py COM5          (Windows: the port from Device Manager, "USB Serial Port")
                python draw_digit.py               (no port: lists the serial ports and exits)
                python draw_digit.py COM5 --test   (no window: sends the 20 stored MNIST test images, prints a table)
                python draw_digit.py --offline     (no board: the same int8 network runs on the PC, to practise drawing)
Keep mnist_int8.npz in the same folder: the script runs the same int8 network to check the board bit for bit.

Protocol, 115200 baud, 8 data bits, no parity, 1 stop bit:
  PC -> board : 0xFF, then 784 bytes x[k] = pixel >> 1 (0..127), row by row (top row first, left to right)
  board -> PC : 46 bytes  'R' | digit | out[0..9] as 10 int32 little endian | cycles as uint32 little endian
"""
import sys, os, struct, time, threading
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
BAUD, REPLY_LEN = 115200, 46

# ---------------- the int8 network, exactly as the core runs it ----------------
M = np.load(os.path.join(HERE, 'mnist_int8.npz'))
W1, b1, W2, b2, S1 = M['W1q'], M['b1q'], M['W2q'], M['b2q'], int(M['S1'])

def run_model(x):
    """x: 784 ints 0..127 -> (out[10] int32, digit). Same integer math as the assembly program."""
    x = np.asarray(x, dtype=np.int64)
    h = np.clip((W1 @ x + b1) >> S1, 0, 127)
    out = W2 @ h + b2
    return out, int(np.argmax(out))          # argmax keeps the first maximum, like the program

# ---------------- drawing -> 28x28 MNIST-style image ----------------
def _area_matrix(n_out, n_in):
    """Matrix that resizes a length-n_in signal to n_out by averaging the overlapping parts (area resize)."""
    R = np.zeros((n_out, n_in))
    scale = n_in / n_out
    for i in range(n_out):
        lo, hi = i * scale, (i + 1) * scale
        for j in range(int(lo), min(n_in, int(np.ceil(hi)))):
            R[i, j] = min(hi, j + 1) - max(lo, j)
        R[i] /= R[i].sum()
    return R

def to_mnist(canvas):
    """canvas: 2-D float array 0..1 (1 = ink). Returns 784 pixels 0..255 prepared like MNIST:
    crop to the ink, scale the longer side to 20 px, put the centre of mass at the centre of 28 x 28."""
    ys, xs = np.nonzero(canvas > 0.05)
    if len(ys) == 0:
        return np.zeros(784, dtype=np.int64)
    crop = canvas[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = crop.shape
    s = 20.0 / max(h, w)
    nh, nw = max(1, int(round(h * s))), max(1, int(round(w * s)))
    small = _area_matrix(nh, h) @ crop @ _area_matrix(nw, w).T
    img = np.zeros((28, 28))
    total = small.sum()
    cy = (small.sum(1) * np.arange(nh)).sum() / total     # centre of mass of the small image
    cx = (small.sum(0) * np.arange(nw)).sum() / total
    oy, ox = int(round(13.5 - cy)), int(round(13.5 - cx))   # where its top-left corner goes
    oy, ox = min(max(oy, 0), 28 - nh), min(max(ox, 0), 28 - nw)
    img[oy:oy + nh, ox:ox + nw] = small
    return np.clip(np.round(img * 255), 0, 255).astype(np.int64).flatten()

def paint(canvas, x0, y0, x1, y1, r=11):
    """Draw a round brush stroke from (x0,y0) to (x1,y1) into the canvas array (soft edge, like a pen)."""
    H, W = canvas.shape
    steps = max(1, int(np.hypot(x1 - x0, y1 - y0) / 2))
    yy, xx = np.mgrid[0:H, 0:W]
    for t in np.linspace(0, 1, steps + 1):
        cx, cy = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        y_lo, y_hi = int(max(0, cy - r - 2)), int(min(H, cy + r + 3))
        x_lo, x_hi = int(max(0, cx - r - 2)), int(min(W, cx + r + 3))
        d = np.hypot(yy[y_lo:y_hi, x_lo:x_hi] - cy, xx[y_lo:y_hi, x_lo:x_hi] - cx)
        ink = np.clip(r + 1 - d, 0, 1)
        np.maximum(canvas[y_lo:y_hi, x_lo:x_hi], ink, out=canvas[y_lo:y_hi, x_lo:x_hi])

# ---------------- serial link ----------------
def classify_on_board(ser, x):
    """Send one image, wait for the 46-byte reply. Returns (digit, out[10], cycles)."""
    ser.reset_input_buffer()
    ser.write(bytes([0xFF]) + bytes(int(v) for v in x))
    r = ser.read(REPLY_LEN)
    if len(r) != REPLY_LEN or r[0] != ord('R'):
        raise IOError(f'bad reply from the board: got {len(r)} bytes {r[:4].hex()}... '
                      '(right COM port? bitstream with the UART loaded? press btnC to reset)')
    out = struct.unpack('<10i', r[2:42])
    cycles = struct.unpack('<I', r[42:46])[0]
    return r[1], np.array(out), cycles

def open_port(port):
    import serial
    return serial.Serial(port, BAUD, timeout=3, write_timeout=3)

def list_ports():
    try:
        from serial.tools import list_ports
        ports = list(list_ports.comports())
    except ImportError:
        print('pyserial is missing: pip install pyserial'); return
    print('Serial ports found:' if ports else 'No serial ports found. Is the Basys 3 plugged in and switched on?')
    for p in ports:
        print(f'  {p.device:10s} {p.description}')
    print('\nRun:  python draw_digit.py <port>     for example  python draw_digit.py COM5')

def self_test(port):
    """Send the 20 stored MNIST test images and compare every output with the PC model."""
    ser = open_port(port); time.sleep(0.2)
    ok = 0
    print(' img  label  board  PC   outputs equal  time (us)')
    for n in range(len(M['vec_pix'])):
        x = M['vec_pix'][n] >> 1
        want, wd = run_model(x)
        d, out, cyc = classify_on_board(ser, x)
        same = bool(np.array_equal(out, want)) and d == wd
        ok += same
        print(f'{n:4d}  {int(M["vec_label"][n]):5d}  {d:5d}  {wd:3d}   {"yes" if same else "NO":13s}  {cyc / 25:9.1f}')
    print(f'\n{ok} / {len(M["vec_pix"])} images: board == PC model bit for bit')

# ---------------- the window ----------------
def gui(port):
    import tkinter as tk
    ser = open_port(port) if port else None
    S = 280                                   # drawing area in screen pixels (10 per MNIST pixel)
    canvas = np.zeros((S, S))
    root = tk.Tk(); root.title('Draw a digit - RISC-V on Basys 3' + ('' if ser else ' (offline: PC model)'))
    root.configure(bg='#222')
    draw = tk.Canvas(root, width=S, height=S, bg='black', highlightthickness=0, cursor='pencil')
    draw.grid(row=0, column=0, rowspan=3, padx=12, pady=12)
    side = tk.Frame(root, bg='#222'); side.grid(row=0, column=1, sticky='n', padx=8, pady=12)
    tk.Label(side, text='what the board sees (28 x 28)', fg='#aaa', bg='#222').pack(anchor='w')
    prev = tk.Canvas(side, width=140, height=140, bg='black', highlightthickness=0); prev.pack(anchor='w')
    big = tk.Label(side, text='?', font=('Consolas', 64, 'bold'), fg='#ffb000', bg='#222'); big.pack(anchor='w')
    bars = tk.Canvas(side, width=230, height=10 * 18, bg='#222', highlightthickness=0); bars.pack(anchor='w')
    info = tk.Label(side, text='draw a digit, then press Send (or Enter)', fg='#ddd', bg='#222',
                    justify='left', font=('Consolas', 10)); info.pack(anchor='w', pady=6)
    last = {}

    def down(e): last['p'] = (e.x, e.y); move(e)
    def move(e):
        x0, y0 = last.get('p', (e.x, e.y))
        draw.create_line(x0, y0, e.x, e.y, fill='white', width=22, capstyle='round', smooth=True)
        paint(canvas, x0, y0, e.x, e.y); last['p'] = (e.x, e.y)
    def clear(*_):
        canvas[:] = 0; draw.delete('all'); prev.delete('all'); bars.delete('all'); big.config(text='?')
    def show_preview(pix):
        prev.delete('all')
        for k, v in enumerate(pix):
            if v:
                g = '#%02x%02x%02x' % (v, v, v); r, c = divmod(k, 28)
                prev.create_rectangle(c * 5, r * 5, c * 5 + 5, r * 5 + 5, fill=g, outline=g)
    def show_bars(out, digit):
        bars.delete('all'); lo, hi = min(out.min(), 0), max(out.max(), 1)
        for i, v in enumerate(out):
            y = i * 18; w = 150 * (v - lo) / (hi - lo)
            bars.create_text(10, y + 8, text=str(i), fill='#ddd', font=('Consolas', 10))
            bars.create_rectangle(24, y + 2, 24 + w, y + 14, fill='#ffb000' if i == digit else '#5a7', outline='')
            bars.create_text(228, y + 8, text=str(int(v)), fill='#aaa', anchor='e', font=('Consolas', 9))
    busy = {'on': False}
    def send(*_):
        if busy['on']: return                 # one picture at a time
        pix = to_mnist(canvas); x = pix >> 1
        show_preview(pix)
        want, wd = run_model(x)
        if ser is None:
            big.config(text=str(wd)); show_bars(want, wd); info.config(text='offline: PC model only'); return
        # talk to the board in a background thread, so the window never freezes
        busy['on'] = True; big.config(text='...'); info.config(fg='#ddd', text='sending to the board ...')
        res = {}
        def work():
            try:
                t = time.time(); res['r'] = classify_on_board(ser, x); res['ms'] = (time.time() - t) * 1000
            except Exception as ex:
                res['err'] = ex
        th = threading.Thread(target=work, daemon=True); th.start()
        def check():
            if th.is_alive():
                root.after(20, check); return
            busy['on'] = False
            if 'err' in res:
                print('ERROR:', res['err']); big.config(text='?')
                info.config(text=str(res['err']), fg='#f66'); return
            d, out, cyc = res['r']; ms = res['ms']
            same = np.array_equal(out, want)
            big.config(text=str(d)); show_bars(out, d)
            msg = (f'board says {d}   (PC model says {wd})\n'
                   f'10 outputs equal to PC model: {"YES" if same else "NO"}\n'
                   f'inference on the board: {cyc} cycles = {cyc / 25:.0f} us\n'
                   f'mode: {"dot4a" if cyc < 60000 else "plain RV32IM"}\n'
                   f'round trip incl. UART: {ms:.0f} ms')
            print(msg.replace('\n', ' | '))
            info.config(fg='#ddd', text=msg)
        root.after(20, check)
    draw.bind('<ButtonPress-1>', down); draw.bind('<B1-Motion>', move)
    draw.bind('<ButtonRelease-1>', lambda e: last.pop('p', None))
    btns = tk.Frame(root, bg='#222'); btns.grid(row=3, column=0, pady=(0, 12))
    tk.Button(btns, text='Send  (Enter)', width=14, command=send).pack(side='left', padx=4)
    tk.Button(btns, text='Clear  (Space)', width=14, command=clear).pack(side='left', padx=4)
    root.bind('<Return>', send); root.bind('<space>', clear)
    root.mainloop()

if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    if '--offline' in sys.argv: gui(None)
    elif not args: list_ports()
    elif '--test' in sys.argv: self_test(args[0])
    else: gui(args[0])
