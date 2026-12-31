#!/usr/bin/perl
# Tells the network's switches that this NAS still listens for Windows' searches (239.255.255.250).
# Switches forget this unless something asks regularly, and nothing here does. It speaks only for this NAS.
use Socket;
my $ip=shift; my $g=inet_aton("239.255.255.250");
sub sum { my $s=0; $s+=$_ for unpack("n*",$_[0]); $s=($s>>16)+($s&0xffff) while $s>>16; return ~$s&0xffff; }
socket(R,PF_INET,SOCK_RAW,2) or exit 1; bind(R,sockaddr_in(0,inet_aton($ip))) or exit 1;
setsockopt(R,0,32,inet_aton($ip)); setsockopt(R,0,33,pack("i",1)); setsockopt(R,0,34,pack("i",0));
setsockopt(R,0,4,pack("C4",0x94,4,0,0)) or exit 1;   # Router Alert, required for these messages
my $m=pack("CCna4",0x16,0,0,$g); substr($m,2,2)=pack("n",sum($m));
send(R,$m,0,sockaddr_in(0,$g)) or exit 1;
