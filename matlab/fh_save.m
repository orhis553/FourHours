function fh_save(path, name, value)
%FH_SAVE Portable version-7 MAT cache with atomic installation.
s = struct();
s.(name) = value;
tmp = [path '.writing.mat'];
if exist('OCTAVE_VERSION','builtin')
    save(tmp,'-struct','s','-mat7-binary');
else
    save(tmp,'-struct','s','-v7');
end
[ok,msg] = movefile(tmp,path,'f');
assert(ok,msg);
end
