(function () {
  var trigger;

  $(document).on('click', '[data-image-preview]', function (event) {
    if ((event.button != null && event.button !== 0) || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;

    var modal = $('#imagePreviewModal');
    if (!modal.length || !$.fn.modal) return;

    event.preventDefault();
    trigger = this;
    var image = modal.find('.image-preview-modal__image');
    var error = modal.find('.image-preview-modal__error');
    var description = $(this).find('img').attr('alt') || 'Image';
    modal.find('#imagePreviewTitle').text(description);
    error.prop('hidden', true);
    image.prop('hidden', false).attr({ alt: description, src: this.href });
    modal.modal('show');
  });

  document.addEventListener('error', function (event) {
    if (!event.target.matches('.image-preview-modal__image')) return;
    event.target.hidden = true;
    $(event.target).siblings('.image-preview-modal__error').prop('hidden', false);
  }, true);

  $(document).on('hidden.bs.modal', '#imagePreviewModal', function () {
    $(this).find('.image-preview-modal__image').removeAttr('src');
    if (trigger && document.contains(trigger)) trigger.focus();
    trigger = null;
  });

  document.addEventListener('turbolinks:before-cache', function () {
    $('#imagePreviewModal').modal('hide');
  });
})();
