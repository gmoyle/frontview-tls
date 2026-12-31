#!/usr/bin/perl
# Handles the Community Edition page. Runs as FrontView's admin account; anything needing
# root goes through FrontView's own spool, using fixed commands only.
do "/frontview/lib/cgi-lib.pl";
do "/frontview/lib/addon.pl";

$D = "/etc/frontview/addons/bin/COMMUNITY";

print "Content-type: text/xml; charset=utf-8\nCache-Control: no-store\n\n<?xml version=\"1.0\" encoding=\"UTF-8\"?>";
print handle();

sub ok   { return "<payload><status>success</status>$_[0]</payload>"; }
sub fail { return "<payload><status>failure</status><error>$_[0]</error></payload>"; }

sub first { return defined $_[0]->[0] ? $_[0]->[0] : ""; }

sub running
{
  my $pid = first(read_file("/var/run/frontview-tls-lan.pid"));
  $pid =~ s/\D//g;
  return 0 if $pid eq "";
  open(my $in, "/proc/$pid/cmdline") or return 0;
  my ($prog) = split /\0/, <$in>;
  return $prog eq "$D/frontview-tls-lan" ? 1 : 0;
}

sub status
{
  my $port = -f "$D/port" ? first(read_file("$D/port")) : 8443;
  $port =~ s/\D//g;
  return ok("<running>" . running() . "</running><port>$port</port>");
}

sub handle
{
  return fail("Sign in to FrontView as admin first.") if $ENV{REMOTE_USER} ne "admin";
  # The header cannot be added by another website, so a hostile page cannot press these buttons
  return fail("This request did not come from the settings page.")
    if $ENV{REQUEST_METHOD} ne "POST" || $ENV{HTTP_X_COMMUNITY} ne "1" || $ENV{CONTENT_LENGTH} > 1024;

  %in = ();
  ReadParse();
  return status() if $in{command} eq "Status";
  return fail("Unknown request.") if $in{command} ne "Toggle" && $in{command} ne "Remove";
  get_default_language_strings("COMMUNITY");
  return fail("FrontView cannot pass commands to the NAS: its folder $SPOOL_PATH is not writable. Nothing was changed.") if !-w $SPOOL_PATH;
  return Remove_Service_xml("COMMUNITY") if $in{command} eq "Remove";

  my $on = $in{enabled} eq "checked";
  my $answer = Toggle_Service_xml("COMMUNITY", $on ? "checked" : "unchecked");
  # FrontView reports success even when the command never ran, so check the program itself
  return $answer if $answer =~ /<status>failure/;
  return fail("Community Edition did not turn " . ($on ? "on." : "off.")) if running() != ($on ? 1 : 0);
  return $answer;
}
