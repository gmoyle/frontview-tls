#!/usr/bin/perl
# Announce this NAS to Windows. It asks the NAS's own UPnP service what it offers and repeats that to the network.
use Socket;
if($>==0){ $)="98 98"; $(=98; $<=$>=98; }   # needs no special rights, so it gives them up
my $ip=shift; my $mc=sockaddr_in(1900,inet_aton("239.255.255.250"));
socket(S,PF_INET,SOCK_DGRAM,17) or exit 1; bind(S,sockaddr_in(0,inet_aton($ip))) or exit 1;
setsockopt(S,0,32,inet_aton($ip)); setsockopt(S,0,33,pack("i",4)); setsockopt(S,0,34,pack("i",0));
my %u;
for my $st("upnp:rootdevice","ssdp:all"){
  send(S,"M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 1\r\nST: $st\r\n\r\n",0,sockaddr_in(1900,inet_aton($ip)));
  while(1){my $r="";vec($r,fileno(S),1)=1;last unless select($r,undef,undef,2);recv(S,my $b,2000,0);
    my($l)=$b=~/^location:\s*(\S+)/im;my($n)=$b=~/^usn:\s*(\S+)/im;my($t)=$b=~/^st:\s*(\S+)/im;my($s)=$b=~/^server:\s*([^\r\n]+)/im;
    $u{$n}=[$t,$l,$s] if $n&&$l&&$t}}
for my $n(sort keys %u){my($t,$l,$s)=@{$u{$n}};
  send(S,"NOTIFY * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nCACHE-CONTROL: max-age=1800\r\nLOCATION: $l\r\nSERVER: $s\r\nNT: $t\r\nUSN: $n\r\nNTS: ssdp:alive\r\n\r\n",0,$mc);
  print "announced $t | $n | $l\n" if -t STDOUT||$ENV{SHOW};select(undef,undef,undef,.1)}
exit(%u?0:1);
