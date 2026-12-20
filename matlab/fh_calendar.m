function [row, season, slot] = fh_calendar(n)
%FH_CALENDAR Local meter clock. Rows start on July 1, including leap day if present.
assert(n == 365*48 || n == 366*48, 'Expected a complete July--June meter year.');
t = (0:n-1)';
day = floor(t/48);
slot = 1 + mod(t,48);
season = 1 + (day>=92) + (day>=184) + (day >= n/48-91);
row = slot + 48*(season-1);
end
