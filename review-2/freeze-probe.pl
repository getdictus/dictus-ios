# Freeze probe, no heavy.sh, no lock: every 0.2 s, start /usr/bin/true; log when it takes over 0.5 s.
use Time::HiRes qw(time sleep); $|=1; my ($n,$slow,$max)=(0,0,0); $SIG{TERM}=sub{printf "probe: %d starts, %d over 0.5 s, longest %.2f s\n",$n,$slow,$max; exit};
while(1){ my $a=time; sleep .2; system "/usr/bin/true"; my $d=time-$a-.2; $n++; $max=$d if $d>$max; if($d>.5){$slow++; printf "%.2f to %.2f: %.2f s\n",$a,time,$d} }
