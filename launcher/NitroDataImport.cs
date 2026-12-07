// Import only the validated retail file tree. No downloads or game data
// are embedded in this source. Compatible with Windows PowerShell 5.1.
using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.Drawing;
using System.Diagnostics;
using System.IO;
using System.Security.Cryptography;
using System.Text;
using System.Windows.Forms;

public static class NitroDataImport {
    public const string RetailHash = "5c5dc9726bf1ed9bf98e97f9aa767d0a7ee29df85afef530c45079250bc3f98f";
    static readonly string[] SystemFiles = {"main.dol","fst.bin","boot.bin","bi2.bin","apploader.img"};
    sealed class Item {
        public string Relative;
        public long Size;
        public Item(string relative,long size) { Relative=relative; Size=size; }
    }
    sealed class Frame {
        public int Index,End;
        public string Path;
        public Frame(int index,int end,string path) { Index=index; End=end; Path=path; }
    }
    static uint BE(byte[] b,int at) {
        return ((uint)b[at]<<24)|((uint)b[at+1]<<16)|((uint)b[at+2]<<8)|b[at+3];
    }
    static void Check(bool ok,string message) {
        if(!ok) throw new InvalidDataException(message);
    }
    static string Normal(string p) { return Path.GetFullPath(p).TrimEnd(Path.DirectorySeparatorChar,Path.AltDirectorySeparatorChar); }
    static bool Within(string a,string b) {
        return a.Equals(b,StringComparison.OrdinalIgnoreCase) ||
            a.StartsWith(b+Path.DirectorySeparatorChar,StringComparison.OrdinalIgnoreCase);
    }
    static void NoLink(string path) {
        Check((File.GetAttributes(path)&FileAttributes.ReparsePoint)==0,"Reparse point is not supported: "+path);
    }
    static string SafeFile(string root,string relative) {
        string p=Path.Combine(root,relative);
        Check(Within(Normal(p),root),"Unsafe file path: "+relative);
        string parent=Path.GetDirectoryName(p);
        while(!parent.Equals(root,StringComparison.OrdinalIgnoreCase)) {
            NoLink(parent);
            parent=Path.GetDirectoryName(parent);
        }
        Check(File.Exists(p),"Missing file: "+relative);
        NoLink(p);
        return p;
    }
    static string Name(byte[] b,int start) {
        Check(start>=0&&start<b.Length,"Invalid FST name offset.");
        int end=Array.IndexOf(b,(byte)0,start);
        Check(end>start,"Invalid FST name.");
        for(int i=start;i<end;i++) Check(b[i]>=32&&b[i]<127,"Non-ASCII FST name.");
        string n=Encoding.ASCII.GetString(b,start,end-start);
        Check(n!="."&&n!=".."&&n.IndexOfAny(Path.GetInvalidFileNameChars())<0&&
              !n.EndsWith(".")&&!n.EndsWith(" ")&&n.IndexOf('/')<0&&n.IndexOf('\\')<0,
              "Unsafe FST name: "+n);
        string stem=n.Split('.')[0].ToUpperInvariant();
        Check(stem!="CON"&&stem!="PRN"&&stem!="AUX"&&stem!="NUL"&&
            !(stem.Length==4&&(stem.StartsWith("COM")||stem.StartsWith("LPT"))&&stem[3]>='0'&&stem[3]<='9'),
            "Reserved FST name: "+n);
        return n;
    }
    static List<Item> Plan(string root,string expectedHash) {
        root=Normal(root);
        NoLink(root);
        var items=new List<Item>();
        foreach(string name in SystemFiles) {
            string rel=Path.Combine("sys",name);
            long size=new FileInfo(SafeFile(root,rel)).Length;
            Check(size>0,"Empty system file: "+name);
            items.Add(new Item(rel,size));
        }
        // Match WiiKit ios_init's required root metadata, not just FST assets.
        foreach(string name in new[]{"ticket.bin","tmd.bin"}) {
            long size=new FileInfo(SafeFile(root,name)).Length;
            Check((name=="ticket.bin"?size==0x2a4:size>=0x1e4&&size<=32*1024*1024),
                "Missing or truncated Wii partition metadata: "+name);
            items.Add(new Item(name,size));
        }
        foreach(string name in new[]{"disc\\header.bin","disc\\region.bin"}) {
            if(File.Exists(Path.Combine(root,name))) {
                long size=new FileInfo(SafeFile(root,name)).Length;
                Check(size==(name.EndsWith("header.bin")?0x100:0x20),"Invalid disc metadata: "+name);
                items.Add(new Item(name,size));
            }
        }
        using(var input=File.OpenRead(SafeFile(root,"sys\\main.dol")))
        using(var sha=SHA256.Create()) {
            string h=BitConverter.ToString(sha.ComputeHash(input)).Replace("-","");
            Check(h.Equals(expectedHash,StringComparison.OrdinalIgnoreCase),"Wrong main.dol revision. Nitro PC requires the retail R7XE69 disc.");
        }
        using(var input=File.OpenRead(SafeFile(root,"sys\\boot.bin"))) {
            byte[] id=new byte[6];
            Check(input.Read(id,0,6)==6&&Encoding.ASCII.GetString(id)=="R7XE69","Wrong disc ID. Expected R7XE69.");
        }
        string fst=SafeFile(root,"sys\\fst.bin");
        Check(new FileInfo(fst).Length<=32*1024*1024,"FST too large.");
        byte[] b=File.ReadAllBytes(fst);
        Check(b.Length>=12&&BE(b,0)==0x01000000&&BE(b,4)==0,"Invalid FST root.");
        uint count=BE(b,8);
        Check(count>1&&12L*count<=b.Length,"Invalid FST entry count.");
        int names=(int)count*12;
        var stack=new Stack<Frame>();
        stack.Push(new Frame(0,(int)count,"files"));
        var seen=new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        int files=0;
        for(int i=1;i<(int)count;i++) {
            while(stack.Count>0&&i>=stack.Peek().End)stack.Pop();
            Check(stack.Count>0,"Invalid FST directory extent.");
            Frame parent=stack.Peek();
            uint tag=BE(b,i*12),offset=BE(b,i*12+4),size=BE(b,i*12+8);
            long pos=(long)names+(tag&0xffffff);
            Check(pos<b.Length,"Invalid FST name pointer.");
            string rel=Path.Combine(parent.Path,Name(b,(int)pos));
            Check(seen.Add(rel),"Duplicate FST path: "+rel);
            if((tag>>24)==1) {
                Check(offset==parent.Index&&size>i&&size<=parent.End,"Invalid FST directory.");
                stack.Push(new Frame(i,(int)size,rel));
            } else {
                Check((tag>>24)==0,"Invalid FST entry type.");
                Check(new FileInfo(SafeFile(root,rel)).Length==size,"Wrong file size: "+rel);
                items.Add(new Item(rel,size));
                files++;
            }
        }
        Check(files>0,"Empty file tree.");
        return items;
    }
    // Full inventory validation, not a cryptographic hash of every asset.
    public static int Validate(string root) { return Plan(root,RetailHash).Count; }
    public static int ValidateForTest(string root,string expectedHash) { return Plan(root,expectedHash).Count; }
    public static bool IsEmpty(string destination) {
        if(File.Exists(destination))return false;
        if(!Directory.Exists(destination))return true;
        NoLink(destination);
        return Directory.GetFileSystemEntries(destination).Length==0;
    }
    public static int Import(string source,string destination,string expectedHash,Action<int,string> progress) {
        source=Normal(source);destination=Normal(destination);
        Check(!Within(source,destination)&&!Within(destination,source),"Choose a source separate from the installation's game-data folder.");
        Check(IsEmpty(destination),"Game-data is not empty. No existing files will be overwritten.");
        List<Item> plan=Plan(source,expectedHash);
        string parent=Path.GetDirectoryName(destination);
        Directory.CreateDirectory(parent);
        NoLink(parent);
        string temp=Path.Combine(parent,".nitro-import-"+Guid.NewGuid().ToString("N"));
        long total=0,done=0;
        foreach(Item item in plan)total+=item.Size;
        DriveInfo drive=new DriveInfo(Path.GetPathRoot(destination));
        if(drive.IsReady) Check(drive.AvailableFreeSpace>=total,"Not enough free disk space.");
        Directory.CreateDirectory(temp);
        try {
            byte[] buffer=new byte[1024*1024];
            foreach(Item item in plan) {
                string src=SafeFile(source,item.Relative),dst=Path.Combine(temp,item.Relative);
                Directory.CreateDirectory(Path.GetDirectoryName(dst));
                using(var input=new FileStream(src,FileMode.Open,FileAccess.Read,FileShare.Read))
                using(var output=new FileStream(dst,FileMode.CreateNew,FileAccess.Write,FileShare.None)) {
                    Check(input.Length==item.Size,"Source changed: "+item.Relative);
                    long copied=0;
                    int n;
                    while((n=input.Read(buffer,0,buffer.Length))>0) {
                        output.Write(buffer,0,n);copied+=n;done+=n;
                        Check(copied<=item.Size,"Source changed: "+item.Relative);
                        if(progress!=null)progress((int)Math.Min(99,done*99/Math.Max(1,total)),item.Relative);
                    }
                    Check(copied==item.Size,"Incomplete copy: "+item.Relative);
                }
            }
            Plan(temp,expectedHash);
            Check(IsEmpty(destination),"Game-data changed during import; no existing data was overwritten.");
            if(Directory.Exists(destination))Directory.Delete(destination,false);
            Directory.Move(temp,destination);
            if(progress!=null)progress(100,"Import complete");
            return plan.Count;
        } finally {
            if(Directory.Exists(temp))Directory.Delete(temp,true);
        }
    }
    public static int ImportImage(string image,string destination,Action<int,string> progress) {
        destination=Normal(destination);
        Check(IsEmpty(destination),"Game-data is not empty. No existing files will be overwritten.");
        string parent=Path.GetDirectoryName(destination);
        NoLink(parent);
        string helper=Path.Combine(parent,"nitro-disc-import.exe");
        Check(File.Exists(helper),"Missing disc-image extractor. Repair the installation.");
        string temp=Path.Combine(parent,".nitro-image-"+Guid.NewGuid().ToString("N"));
        try {
            var start=new ProcessStartInfo {
                FileName=helper, Arguments="\""+Path.GetFullPath(image)+"\" \""+temp+"\"",
                WorkingDirectory=parent,UseShellExecute=false,CreateNoWindow=true,
                RedirectStandardOutput=true,RedirectStandardError=true
            };
            var errors=new StringBuilder();
            using(var process=new Process()) {
                process.StartInfo=start;
                process.ErrorDataReceived+=(s,e)=>{if(e.Data!=null&&errors.Length<8192)errors.AppendLine(e.Data);};
                Check(process.Start(),"Could not start the disc extractor.");
                process.BeginErrorReadLine();
                string line;
                while((line=process.StandardOutput.ReadLine())!=null) {
                    var fields=line.Split(new[]{'\t'},3);
                    int pct;
                    if(fields.Length==3&&fields[0]=="PROGRESS"&&int.TryParse(fields[1],out pct)&&progress!=null)
                        progress(Math.Max(0,Math.Min(99,pct)),fields[2]);
                }
                process.WaitForExit();
                Check(process.ExitCode==0,"Disc extraction failed: "+errors.ToString());
            }
            int count=Validate(temp);
            Check(IsEmpty(destination),"Game-data changed during extraction; no files were overwritten.");
            if(Directory.Exists(destination))Directory.Delete(destination,false);
            Directory.Move(temp,destination);
            if(progress!=null)progress(100,"Import complete");
            return count;
        } finally {
            if(Directory.Exists(temp))Directory.Delete(temp,true);
        }
    }
    public static bool Wizard(IWin32Window owner,string destination) {
        if(!IsEmpty(destination)) {
            MessageBox.Show(owner,"Game-data already contains files. To protect your data, the importer will not replace them. You can manually move the existing folder to a backup before importing.","Nitro game data",MessageBoxButtons.OK,MessageBoxIcon.Information);
            return false;
        }
        var mode=MessageBox.Show(owner,"Choose your own retail Nitro Wii game.\n\nYes: select an ISO, RVZ, WBFS or WIA image.\nNo: select an already extracted folder.\nCancel: skip for now.","Nitro PC - Game data",MessageBoxButtons.YesNoCancel,MessageBoxIcon.Question);
        if(mode==DialogResult.Cancel)return false;
        string source;
        bool image=mode==DialogResult.Yes;
        if(image) {
            using(var picker=new OpenFileDialog()) {
                picker.Title="Select your Nitro Wii disc image";
                picker.Filter="Wii disc images (*.rvz;*.iso;*.wbfs;*.wia)|*.rvz;*.iso;*.wbfs;*.wia";
                picker.CheckFileExists=true;picker.Multiselect=false;
                if(picker.ShowDialog(owner)!=DialogResult.OK)return false;
                source=picker.FileName;
            }
        } else {
            using(var picker=new FolderBrowserDialog()) {
                picker.Description="Select your extracted retail Nitro Wii folder containing sys and files.";
                picker.ShowNewFolderButton=false;
                if(picker.ShowDialog(owner)!=DialogResult.OK)return false;
                source=picker.SelectedPath;
            }
        }
        {
            using(var form=new Form())
            using(var worker=new BackgroundWorker()) {
                form.Text="Nitro PC - Import game data";
                form.ClientSize=new Size(500,145);
                form.FormBorderStyle=FormBorderStyle.FixedDialog;
                form.StartPosition=owner==null?FormStartPosition.CenterScreen:FormStartPosition.CenterParent;
                form.MaximizeBox=false;form.MinimizeBox=false;
                var label=new Label {Text="Validating the supplied retail game...",Location=new Point(16,16),Size=new Size(468,45)};
                var bar=new ProgressBar {Location=new Point(16,70),Size=new Size(468,23),Minimum=0,Maximum=100};
                var hint=new Label {Text="Original files remain unchanged. The import cannot be interrupted.",Location=new Point(16,104),Size=new Size(468,28)};
                form.Controls.Add(label);form.Controls.Add(bar);form.Controls.Add(hint);
                worker.WorkerReportsProgress=true;
                worker.DoWork+=(s,e)=>{
                    int previous=-1;
                    Action<int,string> report=(pct,file)=>{
                        if(pct!=previous){previous=pct;worker.ReportProgress(pct,file);}
                    };
                    e.Result=image?ImportImage(source,destination,report):Import(source,destination,RetailHash,report);
                };
                worker.ProgressChanged+=(s,e)=>{bar.Value=e.ProgressPercentage;label.Text="Importing: "+e.UserState;};
                bool success=false,finished=false;
                worker.RunWorkerCompleted+=(s,e)=>{
                    finished=true;
                    if(e.Error!=null)MessageBox.Show(form,e.Error.Message,"Import failed",MessageBoxButtons.OK,MessageBoxIcon.Error);
                    else {success=true;MessageBox.Show(form,"Game data imported successfully.","Nitro PC",MessageBoxButtons.OK,MessageBoxIcon.Information);}
                    form.Close();
                };
                form.FormClosing+=(s,e)=>{if(!finished)e.Cancel=true;};
                form.Shown+=(s,e)=>worker.RunWorkerAsync();
                form.ShowDialog(owner);
                return success;
            }
        }
    }
}
