function cases = fh_cases()
%FH_CASES Physical, control and boundary tests shared by both execution paths.
p=fh_config();
[u,e0,meta]=fh_fixture(p);
cases=struct('name','dusk','u',u,'initial',e0);
cases(end+1)=struct('name','price_only','u',meta.economic,'initial',e0);
v=u; v(:,3)=1;
cases(end+1)=struct('name','grid_connected','u',v,'initial',p.capacity);
v=u; v(:,3)=0; v(:,1)=v(:,1)*3; v(8,1)=6.4; v(18,2)=4;
cases(end+1)=struct('name','long_island','u',v,'initial',0.12);
root=fileparts(fileparts(mfilename('fullpath')));
items=jsondecode(fileread(fullfile(root,'ai','cases.json')));
for i=1:numel(items)
    d=items(i).net(:); n=numel(d);
    % Attempt to keep a high economic reserve. The grid relay must override it.
    v=[max(d,0)/p.critical,max(-d,0),zeros(n,1),repmat([3 4 5],n,1)];
    cases(end+1)=struct('name',items(i).id,'u',v,'initial',items(i).initial); %#ok<AGROW>
end
end
