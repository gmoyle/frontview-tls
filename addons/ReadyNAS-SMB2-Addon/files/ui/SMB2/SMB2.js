// Settings page for the SMB2 add-on. Passwords are only ever sent in the body of a POST.
self.SMB2_URL = '/addons/SMB2/SMB2_HANDLER.pl';

self.SMB2_post = function(fields, done)
{
  var body = [];
  for (var key in fields)
  {
    body.push(encodeURIComponent(key) + '=' + encodeURIComponent(fields[key]));
  }
  var req = new XMLHttpRequest();
  req.onreadystatechange = function()
  {
    if (req.readyState != 4) { return; }
    var xml = req.status == 200 ? req.responseXML : null;
    var get = function(tag)
    {
      var item = xml ? xml.getElementsByTagName(tag).item(0) : null;
      return item && item.firstChild ? item.firstChild.data : '';
    };
    done(get('status') == 'success', get);
  };
  req.open('POST', SMB2_URL, true);
  req.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
  req.setRequestHeader('X-SMB2', '1');
  req.send(body.join('&'));
}

self.SMB2_el = function(id) { return document.getElementById(id); }

self.SMB2_error = function(get)
{
  alert(get('error') || 'The ReadyNAS did not answer. Reload the page and try again.');
}

self.SMB2_preaction = function() {}

self.SMB2_onloadaction = function()
{
  var field = function(id, text)
  {
    return '<td><label for="' + id + '">' + text + '</label><br />' +
      '<input type="password" id="' + id + '" size="20" maxlength="64" autocomplete="new-password" /></td>';
  };
  SMB2_el('SMB2_form').innerHTML =
    '<div style="padding:5px;">Sign in to your shares with your FrontView users and passwords.<br />' +
    'Users who can sign in: <b><span id="SMB2_users">checking</span></b></div>' +
    '<table border="0" cellpadding="5" cellspacing="0"><tr><td><b>sonos</b><br />Read-only Music<br /><span id="SMB2_sonos_state"></span></td>' +
    field('SMB2_sonos_pw', 'New password') + field('SMB2_sonos_pw2', 'Repeat password') +
    '<td valign="bottom"><input type="button" value="Set password" onclick="SMB2_password();" /></td></tr></table>' +
    '<div style="padding:5px;">The Sonos password needs 8 to 64 letters, numbers or symbols, without spaces. Changes take about 10 seconds to apply.</div>' +
    '<div style="padding:5px;"><input type="checkbox" id="SMB2_fast" disabled="disabled" onclick="SMB2_setFast();" /> ' +
    '<label for="SMB2_fast"><b>Faster file sending</b></label> <span id="SMB2_fast_state"></span><br />' +
    'Uses another way to send files from the ReadyNAS. In tests on an NV+ it made no measurable difference, so it starts off. ' +
    'Switching does not disconnect anyone. If a copy fails while this is on, turn it off.</div>';
  SMB2_refresh();
}

self.SMB2_refresh = function()
{
  SMB2_post({ command: 'Status' }, function(ok, get)
  {
    if (!SMB2_el('SMB2_users')) { return; }
    SMB2_el('SMB2_users').innerHTML = !ok ? 'could not check' : get('users') || 'none yet';
    SMB2_el('SMB2_sonos_state').innerHTML = !ok ? 'Could not check' : get('sonos') == '1' ? 'Password is set' : 'No password yet';
    if (ok) { SMB2_el('SMB2_fast').checked = get('fast') == '1'; }
    SMB2_el('SMB2_fast').disabled = !ok;
    SMB2_el('SMB2_fast_state').innerHTML = ok ? '' : '(could not check)';
  });
}

self.SMB2_password = function()
{
  var first = SMB2_el('SMB2_sonos_pw'), second = SMB2_el('SMB2_sonos_pw2');
  if (first.value != second.value)
  {
    alert('The two passwords do not match.');
    return;
  }
  SMB2_post({ command: 'SetSonos', password: first.value }, function(ok, get)
  {
    if (!ok) { SMB2_error(get); return; }
    first.value = '';
    second.value = '';
    alert('The sonos password has been set.');
    SMB2_refresh();
  });
}

self.SMB2_setFast = function()
{
  var box = SMB2_el('SMB2_fast'), state = SMB2_el('SMB2_fast_state'), on = box.checked;
  box.disabled = true;
  state.innerHTML = '(saving)';
  SMB2_post({ command: 'SetFast', enabled: on ? 'checked' : 'unchecked' }, function(ok, get)
  {
    box.disabled = false;
    if (!ok) { box.checked = !on; }
    state.innerHTML = ok ? '(saved, applies in about 10 seconds)' : '';
    if (!ok) { SMB2_error(get); }
  });
}

self.SMB2_enable = function()
{
  SMB2_el('BUTTON_SMB2_APPLY').disabled = false;
}

self.SMB2_light = function(on)
{
  var addon = NasState.otherAddOnHash['SMB2'], light = SMB2_el('SMB2_ACTIVE_STATE');
  addon.Status = on ? 'on' : 'off';
  addon.RunStatus = on ? 'OK' : 'not_present';
  if (light) { light.src = '/images/LED/' + addon.RunStatus + '.gif'; }
}

self.SMB2_apply = function()
{
  var box = SMB2_el('CHECKBOX_SMB2_ENABLED'), on = box.checked;
  if (!confirm((on ? 'Turn SMB2 on?' : 'Turn SMB2 off?') + ' Anyone using a share will be disconnected.')) { return; }
  SMB2_el('BUTTON_SMB2_APPLY').disabled = true;
  showProgressBar('wait');
  SMB2_post({ command: 'Toggle', enabled: on ? 'checked' : 'unchecked' }, function(ok, get)
  {
    showProgressBar('default');
    if (!ok)
    {
      box.checked = !on;
      SMB2_error(get);
      return;
    }
    SMB2_light(on);
    alert(on ? 'SMB2 file sharing is on.' : 'SMB2 file sharing is off. The original file sharing is back.');
  });
}

self.SMB2_remove = function()
{
  if (!confirm('Remove SMB2 file sharing and the Sonos password? The original file sharing will be used instead. Files in your shares are not touched.')) { return; }
  showProgressBar('wait');
  SMB2_post({ command: 'Remove' }, function(ok, get)
  {
    showProgressBar('default');
    if (!ok) { SMB2_error(get); return; }
    delete NasState.otherAddOnHash['SMB2'];
    remove_element('SMB2');
    if (getNumAddOns() == 0) { SMB2_el('no_addons').className = 'visible'; }
    alert('SMB2 file sharing has been removed.');
  });
}
