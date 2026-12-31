// Page for the Disk Health add-on.
self.DISKHEALTH_el = function(id) { return document.getElementById(id); }

self.DISKHEALTH_post = function(body, done)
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
    done(get('status') == 'success', get, xml);
  };
  req.open('POST', '/addons/DISKHEALTH/DISKHEALTH_HANDLER.pl', true);
  req.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
  req.setRequestHeader('X-DISKHEALTH', '1');
  req.send(body);
}

self.DISKHEALTH_error = function(get)
{
  alert(get('error') || 'The ReadyNAS did not answer. Reload the page and try again.');
}

self.DISKHEALTH_preaction = function() {}

self.DISKHEALTH_onloadaction = function()
{
  DISKHEALTH_el('DISKHEALTH_form').innerHTML = '<div id="DISKHEALTH_disks" style="padding:5px;">Asking the disks...</div>' +
    '<div style="padding:5px;"><input type="button" value="Refresh" onclick="DISKHEALTH_refresh();" /></div>';
  DISKHEALTH_refresh();
}

self.DISKHEALTH_number = function(n) { return String(n).replace(/\B(?=(\d{3})+$)/g, ','); }

self.DISKHEALTH_result = function(d)
{
  if (d('testing') == '1') { return '<b>Test running, about ' + d('left') + '% left</b>'; }
  if (!d('test')) { return 'Never tested'; }
  var kind = { Short: 'Quick', Extended: 'Full' }[d('test')] || d('test'), hours = d('ago');
  var when = hours === '' ? '' : hours < 1 ? ', within the last hour' : hours < 48 ? ', ' + hours + ' running hours ago' : ', ' + Math.round(hours / 24) + ' running days ago';
  var result = d('result');
  if (/^Completed without error/.test(result)) { result = 'passed'; }
  else if (/failure|fatal/i.test(result)) { result = '<span style="color:#b00000;">FAILED</span> (' + result + (/^\d+$/.test(d('sector')) ? ', first at sector ' + d('sector') : '') + ')'; }
  else if (/^Aborted|^Interrupted/.test(result)) { result = 'stopped before it finished'; }
  return kind + ' test ' + result + when;
}

self.DISKHEALTH_disk = function(d, on, busy)
{
  var n = d('number'), verdict = d('verdict');
  var words = { good: ['#007000', 'No problems reported'], passed: ['#007000', 'Passed its Full test'], watch: ['#a05a00', 'Worth watching'], bad: ['#b00000', 'Failing: back up and replace this disk'],
    asleep: ['#666666', 'Asleep'], missing: ['#666666', 'No disk, or it did not answer'], unknown: ['#666666', 'Does not report its health'] }[verdict] || ['#666666', 'Could not check'];
  var html = '<div style="border-top:1px solid #cccccc;padding:6px 0;"><b>Disk ' + n + '</b> ' + d('model') + ' ' + d('serial') +
    '<br /><b style="color:' + words[0] + ';">' + words[1] + '</b>';
  if (verdict == 'asleep' || verdict == 'missing') { return html + '</div>'; }
  var facts = [];
  if (d('hours')) { facts.push('Running for ' + (d('hours') / 8766).toFixed(1) + ' years'); }
  if (d('temperature')) { facts.push(d('temperature') + ' &deg;C'); }
  facts.push('Replaced sectors: ' + (d('replaced') === '' ? 'not reported' : DISKHEALTH_number(d('replaced'))));
  facts.push('Sectors waiting to be checked: ' + (d('pending') === '' ? 'not reported' : DISKHEALTH_number(d('pending'))));
  if (d('unreadable') > 0) { facts.push('Unreadable sectors: ' + DISKHEALTH_number(d('unreadable'))); }
  if (d('errors') > 0) { facts.push('Errors logged: ' + DISKHEALTH_number(d('errors'))); }
  html += '<br />' + facts.join(' &nbsp;|&nbsp; ');
  if (verdict == 'passed')
  {
    html += '<br />The Full test read the whole disk without a problem, so the waiting number looks like an old count. It has not changed since at least ' + d('since') + '.';
  }
  else if (d('pending') > 0)
  {
    html += '<br />' + (d('since') ? 'The waiting number has not changed since at least ' + d('since') + '. ' : '') +
      (d('pending') >= 65000 ? 'A number this close to 65,536 can be a fault in the counter. ' : '') + 'A Full test can show whether the disk is readable.';
  }
  html += '<br />' + DISKHEALTH_result(d) + '<br />';
  if (d('testing') == '1') { return html + '<input type="button" value="Stop test" onclick="DISKHEALTH_stop(' + n + ');" /></div>'; }
  var off = on && !busy ? '' : ' disabled="disabled"';
  return html + '<input type="button" value="Quick test"' + off + ' onclick="DISKHEALTH_test(' + n + ',\'quick\');" /> ' +
    '<input type="button" value="Full test"' + off + ' onclick="DISKHEALTH_test(' + n + ',\'full\');" /></div>';
}

self.DISKHEALTH_refresh = function()
{
  DISKHEALTH_post('command=Status', function(ok, get, xml)
  {
    var box = DISKHEALTH_el('DISKHEALTH_disks'), html = '', busy = false, readers = [];
    if (!box) { return; }
    if (!ok) { box.innerHTML = 'The disks could not be checked. ' + get('error'); return; }
    var items = xml.getElementsByTagName('disk'), on = get('on') == '1';
    for (var i = 0; i < items.length; i++)
    {
      readers.push((function(item) { return function(tag)
      {
        var e = item.getElementsByTagName(tag).item(0);
        return e && e.firstChild ? e.firstChild.data : '';
      }; })(items[i]));
      if (readers[i]('testing') == '1') { busy = true; }
    }
    for (i = 0; i < readers.length; i++) { html += DISKHEALTH_disk(readers[i], on, busy); }
    box.innerHTML = (on ? '' : '<div>Turn Disk Health on to run tests.</div>') + html;
    DISKHEALTH_light(on);
    // Keep the progress current while a test runs and this page is open
    clearTimeout(self.DISKHEALTH_timer);
    if (busy) { self.DISKHEALTH_timer = setTimeout(function() { if (DISKHEALTH_el('DISKHEALTH_disks')) { DISKHEALTH_refresh(); } }, 60000); }
  });
}

self.DISKHEALTH_act = function(body)
{
  showProgressBar('wait');
  DISKHEALTH_post(body, function(ok, get)
  {
    showProgressBar('default');
    if (!ok) { DISKHEALTH_error(get); }
    DISKHEALTH_refresh();
  });
}

self.DISKHEALTH_test = function(n, type)
{
  if (type == 'full' && !confirm('Start a Full test of disk ' + n + '? It takes several hours and the ReadyNAS may be slower until it finishes. Your files are not changed. You can close this page while it runs.')) { return; }
  DISKHEALTH_act('command=Test&disk=' + n + '&type=' + type);
}

self.DISKHEALTH_stop = function(n)
{
  if (confirm('Stop the test on disk ' + n + '?')) { DISKHEALTH_act('command=Stop&disk=' + n); }
}

self.DISKHEALTH_enable = function()
{
  DISKHEALTH_el('BUTTON_DISKHEALTH_APPLY').disabled = false;
}

self.DISKHEALTH_light = function(on)
{
  var addon = NasState.otherAddOnHash['DISKHEALTH'], light = DISKHEALTH_el('DISKHEALTH_ACTIVE_STATE');
  if (!addon) { return; }
  addon.Status = on ? 'on' : 'off';
  addon.RunStatus = on ? 'OK' : 'not_present';
  if (light) { light.src = '/images/LED/' + addon.RunStatus + '.gif'; }
}

self.DISKHEALTH_apply = function()
{
  var box = DISKHEALTH_el('CHECKBOX_DISKHEALTH_ENABLED'), on = box.checked;
  if (!on && !confirm('Turn Disk Health off? Any test that is running will be stopped.')) { return; }
  DISKHEALTH_el('BUTTON_DISKHEALTH_APPLY').disabled = true;
  showProgressBar('wait');
  DISKHEALTH_post('command=Toggle&enabled=' + (on ? 'checked' : 'unchecked'), function(ok, get)
  {
    showProgressBar('default');
    if (!ok)
    {
      box.checked = !on;
      DISKHEALTH_error(get);
      return;
    }
    DISKHEALTH_light(on);
    DISKHEALTH_refresh();
    alert(on ? 'Disk Health is on.' : 'Disk Health is off.');
  });
}

self.DISKHEALTH_remove = function()
{
  if (!confirm('Remove Disk Health from FrontView? Any test that is running will be stopped.')) { return; }
  showProgressBar('wait');
  DISKHEALTH_post('command=Remove', function(ok, get)
  {
    showProgressBar('default');
    if (!ok) { DISKHEALTH_error(get); return; }
    delete NasState.otherAddOnHash['DISKHEALTH'];
    remove_element('DISKHEALTH');
    if (getNumAddOns() == 0) { DISKHEALTH_el('no_addons').className = 'visible'; }
    alert('Disk Health has been removed.');
  });
}
