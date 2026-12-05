//= require jquery
//= require jquery_ujs
//= require selectize

// The custom Super Admin uses full-page navigation and Rails UJS. Keep this
// behavior independent of the JavaScript bundle shipped by Administrate 1.x.
(function () {
  var selectors = [
    '.field-unit--belongs-to select',
    '.field-unit--has-many select',
    '.field-unit--polymorphic select',
    '.field-unit--select select',
  ].join(', ');

  window.jQuery(selectors).each(function () {
    if (!this.selectize) window.jQuery(this).selectize({});
  });

  function visitRow(event) {
    var row = event.target.closest('tr.js-table-row[data-url]');
    if (!row || event.defaultPrevented) return;
    if (
      event.target.closest(
        'a, button, input, select, textarea, label, form, summary, [contenteditable]'
      )
    )
      return;
    if (
      event.type === 'keydown' &&
      (event.target !== row || (event.key !== 'Enter' && event.key !== ' '))
    )
      return;
    if (
      event.type === 'click' &&
      (event.button !== 0 ||
        event.ctrlKey ||
        event.metaKey ||
        event.shiftKey ||
        event.altKey)
    )
      return;
    if (window.getSelection().toString()) return;

    event.preventDefault();
    window.location.assign(row.dataset.url);
  }

  document.addEventListener('click', visitRow);
  document.addEventListener('keydown', visitRow);
})();
