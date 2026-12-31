#!/usr/bin/perl
# Handles the Disk Health page. Runs as FrontView's admin account, which the ReadyNAS already
# allows to run smartctl through sudo. Only the fixed commands below are ever run.
do "/frontview/lib/cgi-lib.pl";
do "/frontview/lib/addon.pl";

$SMARTCTL = $ENV{DISKHEALTH_SMARTCTL} || "sudo /usr/sbin/smartctl";    # DISKHEALTH_* variables are for testing only
$SERVICES = $ENV{DISKHEALTH_SERVICES} || "/etc/default/services";
$LOGS     = $ENV{DISKHEALTH_LOGS} || "/var/log/frontview";
%DISKS = (1 => "hdc", 2 => "hde", 3 => "hdg", 4 => "hdi");

print "Content-type: text/xml; charset=utf-8\nCache-Control: no-store\n\n<?xml version=\"1.0\" encoding=\"UTF-8\"?>";
print handle();

sub ok   { return "<payload><status>success</status>$_[0]</payload>"; }
sub fail { return "<payload><status>failure</status><error>$_[0]</error></payload>"; }

sub lines { my @l; if (open(my $in, $_[0])) { @l = <$in>; close $in; } return @l; }

# What one disk says about itself. -n standby leaves a sleeping disk asleep.
sub disk
{
  my %d = (state => "missing");
  foreach (lines("$SMARTCTL -n standby -a /dev/$DISKS{$_[0]} 2>/dev/null |"))
  {
    $d{state} = "asleep" if /^Device is in (STANDBY|SLEEP)/;
    if (/^Device Model:\s+(.+?)\s*$/)   { $d{model} = $1; $d{state} = "ready"; }
    $d{serial} = $1 if /^Serial Number:\s+(\S+)/;
    $d{passed} = $1 eq "PASSED" ? 1 : 0 if /^SMART overall-health .*:\s+(\S+)/;
    if (/^Self-test execution status:\s+\(\s*(\d+)\)/) { $d{testing} = $1 >> 4 == 15 ? 1 : 0; $d{left} = ($1 & 15) * 10; }
    $d{errors} = $1 if /^ATA Error Count:\s+(\d+)/;
    if (/^\s*(\d+)\s+\S+\s+0x\w+\s+(?:\S+\s+){6}(\d+)/)
    {
      my $name = { 5 => "replaced", 9 => "hours", 194 => "temperature", 197 => "pending", 198 => "unreadable" }->{$1};
      $d{$name} = $2 if $name;
    }
    if (!$d{test} && /^#\s*1\s+(Short|Extended|Conveyance|Selective)\s.*?\s{2,}(\S.*?)\s+(\d+)%\s+(\d+)\s+(\S+)/)
    {
      ($d{test}, $d{result}, $d{tested}, $d{sector}) = ($1, $2, $4, $5);
    }
    # The newest Full test that reached a result; one that was stopped says nothing either way
    if (!$d{full} && /^#\s*\d+\s+Extended\s.*?\s{2,}(\S.*?)\s+\d+%\s+(\d+)\s/)
    {
      my ($result, $at) = ($1, $2);
      ($d{full}, $d{fulltested}) = ($result, $at) if $result !~ /^(Aborted|Interrupted|Self-test routine in progress)/;
    }
  }
  # The disk's own test list counts hours only up to 65535 and then starts again
  $d{ago} = ($d{hours} - $d{tested}) % 65536 if $d{test} && $d{hours} ne "";
  $d{since} = since($d{serial}, $d{pending}) if $d{pending};
  $d{fullago} = ($d{hours} - $d{fulltested}) % 65536 if $d{full} && $d{hours} ne "";
  $d{verdict} = verdict(\%d);
  return \%d;
}

sub verdict
{
  my $d = shift;
  return $d->{state} if $d->{state} ne "ready";
  return "unknown" if $d->{passed} eq "";
  return "bad" if !$d->{passed} || ($d->{result} =~ /failure|fatal/i) || ($d->{full} =~ /failure|fatal/i);
  return "watch" if $d->{replaced} || $d->{unreadable} || $d->{errors};
  return cleared($d) ? "passed" : "watch" if $d->{pending};
  return "good";
}

# True when a Full test in the last 90 running days read the whole disk without a problem,
# and the number of waiting sectors was already the same before that test.
sub cleared
{
  my $d = shift;
  return 0 if $d->{full} !~ /^Completed without error/ || $d->{fullago} eq "" || $d->{fullago} > 2160 || !$d->{since};
  my @t = localtime(time - $d->{fullago} * 3600);
  return $d->{since} le sprintf("%04d-%02d-%02d", $t[5] + 1900, $t[4] + 1, $t[3]) ? 1 : 0;
}

# The earliest saved report from which this disk's waiting sectors have stayed at today's number
sub since
{
  my ($serial, $now) = @_;
  my $since = "";
  foreach my $file (reverse sort glob("$LOGS/disk_smart_*.log"))
  {
    my ($this, $then) = ("", "");
    foreach (lines($file))
    {
      $this = $1 if /^Serial Number:\s+(\S+)/;
      $then = $1 if $this eq $serial && /Current_Pending_Sector.*\s(\d+)\s*$/;
    }
    next if $then eq "";
    last if $then != $now;
    $since = "$1-$2-$3" if $file =~ /_(\d{4})_(\d\d)_(\d\d)\.log$/;
  }
  return $since;
}

sub on { return scalar grep { /^DISKHEALTH=1/ } lines($SERVICES); }

sub status
{
  my $out = "<on>" . (on() ? 1 : 0) . "</on>";
  foreach my $n (sort keys %DISKS)
  {
    my $d = disk($n);
    $out .= "<disk><number>$n</number>";
    foreach (sort keys %$d) { my $v = $d->{$_}; $v =~ s/[^\w .,:\-]//g; $out .= "<$_>$v</$_>"; }
    $out .= "</disk>";
  }
  return ok($out);
}

sub handle
{
  return fail("Sign in to FrontView as admin first.") if $ENV{REMOTE_USER} ne "admin";
  # The header cannot be added by another website, so a hostile page cannot press these buttons
  return fail("This request did not come from the settings page.")
    if $ENV{REQUEST_METHOD} ne "POST" || $ENV{HTTP_X_DISKHEALTH} ne "1" || $ENV{CONTENT_LENGTH} > 1024;

  %in = ();
  ReadParse();
  my ($command, $n) = ($in{command}, $in{disk});
  return status() if $command eq "Status";
  if ($command eq "Test" || $command eq "Stop")
  {
    return fail("Unknown request.") if $n !~ /\A[1-4]\z/;
    my $dev = "/dev/$DISKS{$n}";
    if ($command eq "Stop")
    {
      system("$SMARTCTL -X $dev >/dev/null 2>&1");
      return disk($n)->{testing} ? fail("The test on disk $n did not stop.") : ok("");
    }
    my $type = { quick => "short", full => "long" }->{$in{type}} or return fail("Unknown request.");
    return fail("Turn Disk Health on first.") if !on();
    foreach (sort keys %DISKS) { return fail("Disk $_ is already being tested. Only one disk is tested at a time.") if disk($_)->{testing}; }
    system("$SMARTCTL -t $type $dev >/dev/null 2>&1");
    return disk($n)->{testing} ? ok("") : fail("Disk $n did not start the test.");
  }
  return fail("Unknown request.") if $command ne "Toggle" && $command ne "Remove";
  get_default_language_strings("DISKHEALTH");
  return fail("FrontView cannot pass commands to the NAS: its folder $SPOOL_PATH is not writable. Nothing was changed.") if !-w $SPOOL_PATH;
  return Remove_Service_xml("DISKHEALTH") if $command eq "Remove";
  my $want = $in{enabled} eq "checked" ? 1 : 0;
  my $answer = Toggle_Service_xml("DISKHEALTH", $want ? "checked" : "unchecked");
  # FrontView reports success even when the command never ran, so check the setting itself
  return $answer if $answer =~ /<status>failure/;
  return fail("Disk Health did not turn " . ($want ? "on." : "off.")) if (on() ? 1 : 0) != $want;
  return $answer;
}
