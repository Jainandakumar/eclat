// This is a manifest file that'll be compiled into application.js, which will include all the files
// listed below.
//
// Any JavaScript/Coffee file within this directory, lib/assets/javascripts, vendor/assets/javascripts,
// or any plugin's vendor/assets/javascripts directory can be referenced here using a relative path.
//
// It's not advisable to add code directly here, but if you do, it'll appear at the bottom of the
// compiled file. JavaScript code in this file should be added after the last require_* statement.
//
// Read Sprockets README (https://github.com/rails/sprockets#sprockets-directives) for details
// about supported directives.
//
//= require jquery3
//= require popper
//= require bootstrap
//= require bootstrap-multiselect
//= require jquery_ujs
//= require turbolinks
//= require_tree .

$(document).ready(function(){
  $('[data-toggle="tooltip"]').tooltip(); 
});

// Fit single-table pages to the available viewport, including the actual
// header, filters and pagination rather than assuming a fixed layout height.
var tableViewportFrame;
function scheduleTableViewportResize() {
  cancelAnimationFrame(tableViewportFrame);
  tableViewportFrame = requestAnimationFrame(function() {
    if (!window.jQuery || !$.fn.dataTable) return;

    var tables = $.fn.dataTable.tables();
    if (tables.length !== 1) return;

    var table = $(tables[0]).DataTable();
    var wrapper = table.table().container();
    var scrollBody = wrapper.querySelector('.dataTables_scrollBody');
    if (!scrollBody || !$(wrapper).closest('.data-page').length) return;

    var bodyRect = scrollBody.getBoundingClientRect();
    var wrapperRect = wrapper.getBoundingClientRect();
    var footerSpace = Math.max(0, wrapperRect.bottom - bodyRect.bottom);
    var page = $(wrapper).closest('.data-page')[0];
    var bottomPadding = parseFloat(window.getComputedStyle(page).paddingBottom) || 0;
    var available = window.innerHeight - (bodyRect.top + window.scrollY) - footerSpace - bottomPadding - 24;
    var height = Math.max(120, Math.floor(available));
    var settings = table.settings()[0];
    if (scrollBody.style.maxHeight !== height + 'px' || settings.oScroll.sY !== height + 'px') {
      settings.oScroll.sY = height + 'px';
      scrollBody.style.maxHeight = height + 'px';
      table.columns.adjust();
    }
  });
}

$(document).on('init.dt', scheduleTableViewportResize);
document.addEventListener('turbolinks:load', scheduleTableViewportResize);
window.addEventListener('load', scheduleTableViewportResize);
window.addEventListener('resize', scheduleTableViewportResize);

// Turbolinks caches the DOM, but not DataTables' JavaScript state. Restore
// the original table before caching so a back navigation can initialize it once.
document.addEventListener('turbolinks:before-cache', function() {
  if (!window.jQuery || !$.fn.dataTable) return;

  $($.fn.dataTable.tables()).each(function() {
    var $table = $(this);
    $table.DataTable().destroy();
    $table.find('thead tr.column-filter-row').remove();
  });
});
