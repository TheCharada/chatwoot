// Use the Selectize instance supplied by the Super Admin compatibility bundle.
export const initializeAssociationSearch = () => {
  const $ = window.jQuery;
  if (!$?.fn?.selectize) return;

  document
    .querySelectorAll('.field-unit--belongs-to-search select[data-url]')
    .forEach(element => {
      if (element.selectize) return;

      $(element).selectize({
        valueField: 'id',
        labelField: 'dashboard_display_name',
        searchField: ['dashboard_display_name', 'id', 'email'],
        create: false,
        load(query, callback) {
          const term = query.trim();
          if (!term) {
            callback();
            return;
          }

          const url = new URL(element.dataset.url, window.location.origin);
          url.searchParams.set('search', term);
          fetch(url, { headers: { Accept: 'application/json' } })
            .then(response => {
              if (!response.ok) throw new Error(`HTTP ${response.status}`);
              return response.json();
            })
            .then(data => callback(data.resources))
            .catch(() => callback());
        },
      });
    });
};
