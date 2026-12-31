#!/usr/bin/perl
# Handles the SMB2 settings page. Runs as FrontView's admin account; anything needing
# root goes through FrontView's own spool, using fixed commands only.
do "/frontview/lib/cgi-lib.pl";
do "/frontview/lib/addon.pl";

$BASE = $ENV{SMB2_BASE} || "/etc/frontview/addons/bin/SMB2";
$SONOS = "$BASE/private/sonos";
$FAST = "$BASE/private/fast";     # 1 when faster file sending is on
$STOCKPASS = $ENV{SMB2_STOCKPASS} || "/etc/samba/smbpasswd";   # FrontView's own users

$NOQUEUE = "FrontView cannot pass commands to the NAS: its folder $SPOOL_PATH is not writable. Nothing was changed.";

print "Content-type: text/xml; charset=utf-8\nCache-Control: no-store\n\n<?xml version=\"1.0\" encoding=\"UTF-8\"?>";
print handle();

sub ok   { return "<payload><status>success</status>$_[0]</payload>"; }
sub fail { return "<payload><status>failure</status><error>$_[0]</error></payload>"; }

sub handle
{
  return fail("Sign in to FrontView as admin first.") if $ENV{REMOTE_USER} ne "admin";
  # The header cannot be added by another website, so a hostile page cannot press these buttons
  return fail("This request did not come from the settings page.")
    if $ENV{REQUEST_METHOD} ne "POST" || $ENV{HTTP_X_SMB2} ne "1" || $ENV{CONTENT_LENGTH} > 4096;

  %in = ();
  ReadParse();
  my $command = $in{command};
  if ($command eq "Status")
  {
    return ok("<sonos>" . (-s $SONOS ? 1 : 0) . "</sonos><fast>" . fast() . "</fast><users>" . join(", ", users()) . "</users>");
  }
  return set_sonos($in{password}) if $command eq "SetSonos";
  return set_fast($in{enabled}) if $command eq "SetFast";
  if ($command eq "Toggle")
  {
    my $on = $in{enabled} eq "checked";
    return fail("Set the FrontView admin password first, on FrontView's Security page.") if $on && !grep { $_ eq "admin" } users();
    get_default_language_strings("SMB2");
    return fail($NOQUEUE) if !-w $SPOOL_PATH;
    my $answer = Toggle_Service_xml("SMB2", $on ? "checked" : "unchecked");
    # FrontView reports success even when the command never ran, so check the server itself
    return $answer if $answer =~ /<status>failure/;
    my $running = system("$BASE/running.sh >/dev/null 2>&1") == 0;
    return fail("SMB2 file sharing did not turn " . ($on ? "on." : "off.")) if ($running ? 1 : 0) != ($on ? 1 : 0);
    return $answer;
  }
  if ($command eq "Remove")
  {
    get_default_language_strings("SMB2");
    return fail($NOQUEUE) if !-w $SPOOL_PATH;
    return Remove_Service_xml("SMB2");
  }
  return fail("Unknown request.");
}

# FrontView users that have a password and are not locked
sub users
{
  my @found;
  for (@{ read_file($STOCKPASS) })
  {
    my ($name, undef, undef, $hash, $flags) = split /:/;
    push @found, $name if $name =~ /^[\w.\-]+$/ && $name !~ /^(nobody|root)$/ && $hash =~ /^[0-9A-Fa-f]{32}$/ && $flags !~ /D/;
  }
  return @found;
}

sub fast
{
  my $value = open(IN, $FAST) ? <IN> : "";
  close(IN);
  return $value =~ /^1/ ? 1 : 0;
}

# The add-on's watcher sees the new file and applies it within about 10 seconds
sub set_fast
{
  my $enabled = shift;
  return fail("Unknown request.") if $enabled !~ /\A(un)?checked\z/;
  my $saved = open(OUT, ">$FAST.new") && print(OUT $enabled eq "checked" ? "1\n" : "0\n") && close(OUT) && rename("$FAST.new", $FAST);
  return $saved ? ok("<fast>" . fast() . "</fast>") : fail("The setting could not be saved.");
}

sub set_sonos
{
  my $password = shift;
  return fail("Open FrontView over https to set a password.")
    if lc($ENV{HTTPS}) ne "on" && $ENV{REMOTE_ADDR} ne "127.0.0.1";
  return fail("Use 8 to 64 letters, numbers or symbols, without spaces.") if $password !~ /\A[\x21-\x7e]{8,64}\z/;

  my $uid = (getpwnam("nobody"))[2];
  my $hash = uc unpack("H*", md4(join "", map { "$_\0" } split //, $password));
  umask 077;
  my $saved = open(OUT, ">$SONOS.new")
    && printf(OUT "nobody:%d:%s:%s:[U          ]:LCT-%08X:\n", $uid, "X" x 32, $hash, time)
    && close(OUT) && rename("$SONOS.new", $SONOS);
  return $saved ? ok("") : fail("The password could not be saved.");
}

# MD4 (RFC 1320), which is how Windows file sharing stores passwords
sub md4
{
  my $m = shift;
  my $bits = 8 * length $m;
  $m .= "\x80";
  $m .= "\0" while length($m) % 64 != 56;
  $m .= pack "VV", $bits, 0;
  my @s = (0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476);
  my @order = ([0..15], [map { my $c = $_; map { $c + 4 * $_ } 0..3 } 0..3], [0,8,4,12,2,10,6,14,1,9,5,13,3,11,7,15]);
  my @shift = ([3,7,11,19], [3,5,9,13], [3,9,11,15]);
  my @add = (0, 0x5a827999, 0x6ed9eba1);
  while ($m =~ /(.{64})/gs)
  {
    my @x = unpack "V16", $1;
    my ($a, $b, $c, $d) = @s;
    for my $r (0..2)
    {
      for my $i (0..15)
      {
        my $f = $r == 0 ? (($b & $c) | (~$b & 0xffffffff & $d)) : $r == 1 ? (($b & $c) | ($b & $d) | ($c & $d)) : ($b ^ $c ^ $d);
        my $t = $a + $f + $x[$order[$r][$i]] + $add[$r];
        $t -= 4294967296 * int($t / 4294967296);
        my $n = $shift[$r][$i % 4];
        my $rot = (($t << $n) & 0xffffffff) | ($t >> (32 - $n));
        ($a, $b, $c, $d) = ($d, $rot, $b, $c);
      }
    }
    my @n = ($a, $b, $c, $d);
    for (0..3) { $s[$_] += $n[$_]; $s[$_] -= 4294967296 if $s[$_] >= 4294967296; }
  }
  return pack "V4", @s;
}
