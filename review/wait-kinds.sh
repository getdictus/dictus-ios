T=$1; L=$T/kinds.lock; : >>$L
lockf -k $L sleep 7 & sleep .5
show() { echo "$1: $(ps -o stat=,time=,pcpu= -p $2)"; }
( exec 9>>$L; exec lockf -s -t 20 9 ) & a=$!
( exec 9>>$L; exec lockf -s 9 ) & b=$!
( exec lockf -k -s -t 20 $L true ) & c=$!
( exec lockf -k -s $L true ) & d=$!
( exec 9>>$L; exec perl -e 'alarm 20; open(my $l, ">>&=", 9) or die; flock($l, 2) or die' ) & e=$!
sleep 4
show "fd, -t      " $a; show "fd, no -t   " $b; show "file, -t    " $c; show "file, no -t " $d; show "perl flock  " $e
wait; echo end
