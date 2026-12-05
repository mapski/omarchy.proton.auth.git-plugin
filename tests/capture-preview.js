// Run only in a disposable Wayland session. Uses public demo accounts, but the
// real copy path must not replace the user's desktop clipboard.
const fs=require('node:fs'),os=require('node:os'),path=require('node:path'),{spawnSync}=require('node:child_process');
const dir=fs.mkdtempSync(path.join(os.tmpdir(),'protonauth-preview-'));
try {
 const output=process.env.PROTONAUTH_LAYOUT_PREVIEW;
 if(!output || !path.isAbsolute(output)) throw new Error('Set PROTONAUTH_LAYOUT_PREVIEW to an absolute PNG path.');
 const runtime=process.env.XDG_RUNTIME_DIR, display=process.env.WAYLAND_DISPLAY;
 const tempPrefix=fs.realpathSync(os.tmpdir()) + path.sep;
 if(!runtime || !display || !/^wayland-[0-9]+$/.test(display) ||
    !fs.realpathSync(runtime).startsWith(tempPrefix) ||
    !fs.lstatSync(path.join(runtime, display),{throwIfNoEntry:false})?.isSocket())
   throw new Error('Capture needs a private temporary Wayland runtime and clipboard.');
 const omarchy=process.env.OMARCHY_PATH||'/usr/share/omarchy';
 for (const name of ['Commons','Ui']) fs.symlinkSync(path.join(omarchy,'shell',name),path.join(dir,name));
 const home=path.join(dir,'home'), theme=path.join(home,'.local/state/omarchy/current/theme');
 fs.mkdirSync(theme,{recursive:true});
 fs.copyFileSync(path.join(omarchy,'themes/tokyo-night/colors.toml'),path.join(theme,'colors.toml'));
 fs.symlinkSync(path.resolve(__dirname,'..'),path.join(dir,'plugin'));
 fs.writeFileSync(path.join(dir,'shell.qml'),fs.readFileSync(path.join(__dirname,'qml/preview.qml'),'utf8').replace('"../../" as Plugin','"plugin" as Plugin'));
 // Qt's software scene graph reliably includes text in grabToImage captures.
 const r=spawnSync('quickshell',['-p',dir,'--no-duplicate'],{encoding:'utf8',timeout:14000,
   env:{...process.env,HOME:home,XDG_CONFIG_HOME:path.join(home,'.config'),XDG_DATA_HOME:path.join(home,'.local/share'),
     XDG_STATE_HOME:path.join(home,'.local/state'),XDG_CACHE_HOME:path.join(home,'.cache'),QT_QUICK_BACKEND:'software'}});
 const log=r.stdout+r.stderr;
 if(process.env.PROTONAUTH_LAYOUT_LOG) fs.writeFileSync(process.env.PROTONAUTH_LAYOUT_LOG,log);
 if(r.status!==0 || !r.stdout.includes('PREVIEW_PASS') || /PREVIEW_FAIL|TypeError|ReferenceError|Binding loop|Failed to load configuration|Unable to assign|without rebuilding the package/.test(log)) throw new Error(log);
 if(!fs.readFileSync(output).subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10]))) throw new Error('Preview is not a PNG.');
 console.log('Synthetic panel preview captured.');
}finally{fs.rmSync(dir,{recursive:true,force:true});}
