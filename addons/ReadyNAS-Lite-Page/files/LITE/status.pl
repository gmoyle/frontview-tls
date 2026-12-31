#!/usr/bin/perl
# Read-only status for the light page, as JSON. Uses no FrontView libraries, which are slow to load.
use strict;
my $health = $ENV{LITE_HEALTH} || "/ramfs/readynas-monitor/health";
my $shares = $ENV{LITE_SHARES} || "/etc/frontview/samba/Shares.conf";

print "Content-type: application/json; charset=utf-8\nCache-Control: no-store\n\n";
if ($ENV{REMOTE_USER} ne "admin") { print '{"error":"Sign in as admin first."}'; exit; }

sub lines { open(my $in, "<", $_[0]) or return; return <$in>; }
sub text  { my $t = shift; $t =~ s/([\\"])/\\$1/g; $t =~ s/[\x00-\x1f]//g; return "\"$t\""; }

my %out;
$out{uptime} = int((split ' ', (lines("/proc/uptime"))[0])[0]);
$out{load} = (split ' ', (lines("/proc/loadavg"))[0])[0] + 0;
my %mem = map { /^(\w+):\s+(\d+)/ ? ($1, $2) : () } lines("/proc/meminfo");
$out{mem} = int(100 * ($mem{MemTotal} - $mem{MemFree} - $mem{Buffers} - $mem{Cached}) / $mem{MemTotal} + 0.5) if $mem{MemTotal};

# Collected every minute for Home Assistant
my @found = stat($health);
if (@found)
{
  $out{age} = time - $found[9];
  $out{age} = 0 if $out{age} < 0;
  foreach (lines($health)) { $out{$1} = $2 if /^(capacity|used|available|temperature|fan|volume_ok|redundant|disk[1-4]_(?:ok|temp)) (\d+)$/; }
}

# What is running, judged by the programs themselves rather than FrontView's settings
my %prog = ("/etc/frontview/addons/bin/SMB2/smbd" => "smb2", "/etc/readynas-monitor/monitor" => "ha");
$out{smb2} = $out{ha} = 0;
opendir(my $dir, "/proc");
foreach my $pid (grep { /^\d+$/ } readdir $dir)
{
  open(my $in, "<", "/proc/$pid/cmdline") or next;
  my ($name) = split /\0/, (<$in> || "");
  $out{$prog{$name}} = 1 if defined $name && $prog{$name};
}

# Devices using the shares now (port 445 or 139, state 01 = connected). This processor prints addresses in reading order.
my %seen;
foreach (lines("/proc/net/tcp"))
{
  my (undef, $local, $remote, $state) = split;
  next unless $state eq "01" && $local =~ /:(?:01BD|008B)$/ && $remote =~ /^([0-9A-F]{8}):/;
  $seen{join ".", unpack "C4", pack "H8", $1} = 1;
}

my @shares;
foreach (lines($shares))
{
  if (/^\s*\[([^\]]+)\]/) { push @shares, [$1, ""]; }
  elsif (@shares && /^\s*comment\s*=\s*"?(.*?)"?\s*$/) { $shares[-1][1] = $1; }
}
push @shares, ["Music", "Read-only music"] if $out{smb2} && !grep { lc $_->[0] eq "music" } @shares;

print "{", join(",", map { "\"$_\":$out{$_}" } sort keys %out),
  ",\"devices\":[", join(",", map { text($_) } sort keys %seen), "]",
  ",\"shares\":[", join(",", map { "[" . text($_->[0]) . "," . text($_->[1]) . "]" } @shares), "]}";
