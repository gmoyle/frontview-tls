#!/usr/bin/perl
use strict;
use warnings;
use Fcntl qw(:DEFAULT :flock);
use POSIX ();
$ENV{PATH}='/usr/bin:/bin';
my $cache='/ramfs/readynas-monitor';
umask 0022;
mkdir $cache,0755 unless -d $cache;
my @st=lstat($cache);
die "invalid cache" unless @st && -d _ && !-l $cache && $st[4]==$> && ($st[2]&0022)==0;
die "invalid uid" if $>==0;
my $inventory=(@ARGV && $ARGV[0] eq 'inventory');
my $name=$inventory?'inventory':'health';
sysopen(my $guard,"$cache/$name.lock",O_CREAT|O_WRONLY,0600) or die $!;
flock($guard,LOCK_EX|LOCK_NB) or exit;
sub save {
 my ($data)=@_;
 my $tmp="$cache/$name.$$";
 sysopen(my $file,$tmp,O_CREAT|O_WRONLY|O_EXCL,0644) or die $!;
 print $file $data or die $!;
 close $file or die $!;
 rename($tmp,"$cache/$name") or die $!;
}
if($inventory){
 my ($count,$bytes,$errors,$visited)=(0,0,0,0);
 my $base='/c/media/Music';
 die unless -d $base && !-l $base && !-l '/c/media';
 my $dev=(stat($base))[0];
 die if $dev==(stat('/'))[0];
 my @queue=($base);
 alarm 1800;
 while(@queue){
  my $path=pop @queue;
  if(!opendir(D,$path)){$errors++;next}
  while(defined(my $n=readdir D)){
   next if $n eq '.' || $n eq '..';
   my $p="$path/$n";
   my @s=lstat($p);
   if(!@s){$errors++;next}
   next if $s[0]!=$dev || -l _;
   if(-d _){push @queue,$p}
   elsif(-f _){$count++;$bytes+=$s[7]}
   select(undef,undef,undef,0.1) if ++$visited%100==0;
  }
  closedir D;
 }
 save(join(' ',$count,$bytes,time,$errors)."\n");
 exit;
}
my %data;
for my $flag ('-Pk','-i'){
 open(my $df,'-|','/bin/df',$flag,'/c') or next;
 while(<$df>){
  if(m{^/dev/\S+\s+(\d+)\s+(\d+)\s+(\d+)\s+\d+%\s+/c\s*$}){
   if($flag eq '-Pk'){@data{qw(capacity used available)}=map {$_*1024} ($1,$2,$3)}
   else{$data{inodes}=$2}
  }
 }
 close $df;
}
my $log='/var/log/frontview/enclosure.log';
if(open(my $fh,'<',$log)){
 my $age=time-(stat($fh))[9];
 if(open(my $up,'<','/proc/uptime')){
  my $seconds=int((split / /,scalar <$up>)[0]);
  $data{health_time}=$seconds-$age if $age>=0 && $age<=$seconds;
  close $up;
 }
 while(<$fh>){
  if(/^fan!!1!!.*?descr=(\d+)RPM/){$data{fan}=$1}
  if(/^temp!!1!!.*?descr=(\d+)(?:\.\d+)?C/){$data{temperature}=$1}
  if(/^volume!!1!!status=([^:]+)/){
   $data{volume_ok}=($1 eq 'ok'?1:0);
   $data{redundant}=(/[,;] Redundant;/?1:0);
  }
  if(/^disk!!([1-4])!!status=([^:]+)/){
   my $num=$1;
   $data{"disk${num}_ok"}=($2 eq 'ok'?1:0);
   $data{"disk${num}_temp"}=$1 if /, (\d+)C\//;
  }
 }
 close $fh;
}
save(join('',map {"$_ $data{$_}\n"} sort keys %data));
