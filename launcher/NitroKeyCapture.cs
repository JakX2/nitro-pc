// WinForms modal key capture. Windows set-1 scan codes map to SDL physical
// scancode names; virtual-key letters are layout-dependent and not suitable.
using System;
using System.Drawing;
using System.Windows.Forms;

public static class NitroKeyCapture {
    public static string Decode(int scan, bool extended) {
        if (extended) {
            switch (scan) {
                case 0x1c: return "Keypad Enter";
                case 0x1d: return "Right Ctrl";
                case 0x38: return "Right Alt";
                case 0x47: return "Home";
                case 0x48: return "Up";
                case 0x49: return "PageUp";
                case 0x4b: return "Left";
                case 0x4d: return "Right";
                case 0x4f: return "End";
                case 0x50: return "Down";
                case 0x51: return "PageDown";
                case 0x52: return "Insert";
                case 0x53: return "Delete";
                default: return null;
            }
        }
        if (scan >= 0x02 && scan <= 0x0b) return "1234567890"[scan-0x02].ToString();
        if (scan >= 0x10 && scan <= 0x19) return "QWERTYUIOP"[scan-0x10].ToString();
        if (scan >= 0x1e && scan <= 0x26) return "ASDFGHJKL"[scan-0x1e].ToString();
        if (scan >= 0x2c && scan <= 0x32) return "ZXCVBNM"[scan-0x2c].ToString();
        switch (scan) {
            case 0x0e: return "Backspace";
            case 0x0f: return "Tab";
            case 0x1c: return "Return";
            case 0x1d: return "Left Ctrl";
            case 0x2a: return "Left Shift";
            case 0x36: return "Right Shift";
            case 0x38: return "Left Alt";
            case 0x39: return "Space";
            case 0x47: return "Keypad 7";
            case 0x48: return "Keypad 8";
            case 0x49: return "Keypad 9";
            case 0x4b: return "Keypad 4";
            case 0x4c: return "Keypad 5";
            case 0x4d: return "Keypad 6";
            case 0x4f: return "Keypad 1";
            case 0x50: return "Keypad 2";
            case 0x51: return "Keypad 3";
            case 0x52: return "Keypad 0";
            default: return null;
        }
    }

    private sealed class Filter : IMessageFilter {
        private readonly Form form;
        private readonly Label label;
        public string Result;
        public Filter(Form form, Label label) { this.form=form; this.label=label; }
        public bool PreFilterMessage(ref Message m) {
            // Observe only key-down messages in the active modal capture dialog.
            if (!form.ContainsFocus || (m.Msg != 0x100 && m.Msg != 0x104)) return false;
            long flags=m.LParam.ToInt64();
            if ((flags & (1L<<30)) != 0) return true; // ignore auto-repeat
            int scan=(int)((flags>>16)&255);
            bool ext=(flags & (1L<<24)) != 0;
            if (scan == 1 && !ext) { form.DialogResult=DialogResult.Cancel; return true; }
            string name=Decode(scan,ext);
            if (name == null) {
                label.Text="Unsupported key. Try another, or press Escape to cancel.";
                return true;
            }
            Result=name;
            form.DialogResult=DialogResult.OK;
            return true;
        }
    }

    public static string Capture(IWin32Window owner) {
        using (var form=new Form()) {
            form.Text="Nitro - press a key";
            form.StartPosition=FormStartPosition.CenterParent;
            form.FormBorderStyle=FormBorderStyle.FixedDialog;
            form.MaximizeBox=false; form.MinimizeBox=false;
            form.ShowInTaskbar=false;
            form.ClientSize=new Size(390,120);
            var label=new Label();
            label.Text="Press the physical key to bind. Escape cancels. Mouse buttons can be typed manually.";
            label.SetBounds(12,12,365,54);
            form.Controls.Add(label);
            var cancel=new Button();
            cancel.Text="Cancel";
            cancel.SetBounds(270,78,100,30);
            cancel.DialogResult=DialogResult.Cancel;
            form.Controls.Add(cancel);
            form.CancelButton=cancel;
            var filter=new Filter(form,label);
            Application.AddMessageFilter(filter);
            try {
                return form.ShowDialog(owner)==DialogResult.OK ? filter.Result : null;
            } finally { Application.RemoveMessageFilter(filter); }
        }
    }
}
