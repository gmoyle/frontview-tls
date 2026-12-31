// Page for the Community Edition add-on.
self.COMMUNITY_el = function(id) { return document.getElementById(id); }

self.COMMUNITY_post = function(body, done)
{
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
  req.open('POST', '/addons/COMMUNITY/COMMUNITY_HANDLER.pl', true);
  req.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
  req.setRequestHeader('X-COMMUNITY', '1');
  req.send(body);
}

self.COMMUNITY_error = function(get)
{
  alert(get('error') || 'The ReadyNAS did not answer. Reload the page and try again.');
}

self.COMMUNITY_preaction = function() {}

self.COMMUNITY_onloadaction = function()
{
  COMMUNITY_el('COMMUNITY_form').innerHTML = '<div id="COMMUNITY_state" style="padding:5px;">Checking...</div>';
  COMMUNITY_refresh();
}

self.COMMUNITY_refresh = function()
{
  COMMUNITY_post('command=Status', function(ok, get)
  {
    var box = COMMUNITY_el('COMMUNITY_state'), on = get('running') == '1', name = location.hostname;
    if (!box) { return; }
    if (!ok) { box.innerHTML = 'Could not check. ' + get('error'); return; }
    var link = 'https://' + name + ':' + get('port') + '/admin/';
    box.innerHTML = (on ? 'FrontView for current browsers: <a href="' + link + '" target="_blank">' + link + '</a>' : 'Off: current browsers cannot open FrontView.') +
      '<br />Quick Page: <a href="/lite/" target="_blank">status, shares and switches</a>';
    COMMUNITY_light(on);
  });
}

self.COMMUNITY_enable = function()
{
  COMMUNITY_el('BUTTON_COMMUNITY_APPLY').disabled = false;
}

self.COMMUNITY_light = function(on)
{
  var addon = NasState.otherAddOnHash['COMMUNITY'], light = COMMUNITY_el('COMMUNITY_ACTIVE_STATE');
  if (!addon) { return; }
  addon.Status = on ? 'on' : 'off';
  addon.RunStatus = on ? 'OK' : 'not_present';
  if (light) { light.src = '/images/LED/' + addon.RunStatus + '.gif'; }
}

self.COMMUNITY_apply = function()
{
  var box = COMMUNITY_el('CHECKBOX_COMMUNITY_ENABLED'), on = box.checked;
  if (!on && !confirm('Turn this off? Chrome, Edge and other current browsers will no longer be able to open FrontView, so you may not be able to come back here to turn it on.')) { return; }
  COMMUNITY_el('BUTTON_COMMUNITY_APPLY').disabled = true;
  showProgressBar('wait');
  COMMUNITY_post('command=Toggle&enabled=' + (on ? 'checked' : 'unchecked'), function(ok, get)
  {
    showProgressBar('default');
    if (!ok)
    {
      box.checked = !on;
      COMMUNITY_error(get);
      return;
    }
    COMMUNITY_light(on);
    COMMUNITY_refresh();
    alert(on ? 'Community Edition is on.' : 'Community Edition is off.');
  });
}

self.COMMUNITY_remove = function()
{
  if (!confirm('Remove Community Edition and the Quick Page? Current browsers will no longer be able to open FrontView. SMB2 and Disk Health stay installed.')) { return; }
  showProgressBar('wait');
  COMMUNITY_post('command=Remove', function(ok, get)
  {
    showProgressBar('default');
    if (!ok) { COMMUNITY_error(get); return; }
    delete NasState.otherAddOnHash['COMMUNITY'];
    remove_element('COMMUNITY');
    if (getNumAddOns() == 0) { COMMUNITY_el('no_addons').className = 'visible'; }
    alert('Community Edition has been removed.');
  });
}
