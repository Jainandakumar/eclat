(function () {
  document.addEventListener('submit', function (event) {
    var form = event.target;
    if (!form.matches('.pending-approval-export')) return;
    if (!window.jQuery || !$.fn.dataTable || !$.fn.dataTable.isDataTable('#pending_approval_table_id')) return;

    var rows = $('#pending_approval_table_id').DataTable().rows({ search: 'applied', order: 'applied' }).nodes().toArray();
    form.querySelector('[name="item_ids"]').value = rows.map(function (row) { return row.dataset.itemId; }).filter(Boolean).join(',');
    form.querySelector('[name="filtered"]').value = '1';
  }, true);
})();
