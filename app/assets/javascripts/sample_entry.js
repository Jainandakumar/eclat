(function () {
  document.addEventListener('submit', function (event) {
    var form = event.target;
    if (!form.matches('.sample-entry__form')) return;

    var summary = form.querySelector('.sample-entry__errors');
    var list = summary.querySelector('.sample-entry__error-list');
    var errors = [];

    form.querySelectorAll('[data-sample-entry-row]').forEach(function (row) {
      var number = row.dataset.sampleEntryRow;
      var type = row.querySelector('.sample-entry__type');
      var description = row.querySelector('.sample-entry__description');
      var quantity = row.querySelector('.sample-entry__quantity');
      var photo = row.querySelector('.sample-entry__file');
      var quantityValue = quantity.value.trim();

      check(type, !type.value, 'Select a valid sample type.', number, errors);
      check(description, !description.value.trim(), 'Enter a description.', number, errors);
      check(quantity, !/^[0-9]+$/.test(quantityValue) || Number(quantityValue) < 1 || Number(quantityValue) > 2147483647, 'Enter a whole number of at least 1.', number, errors);
      var file = photo.files[0];
      var supportedTypes = ['image/jpeg', 'image/png', 'image/gif', 'image/webp'];
      var photoMessage = !file && row.dataset.existingPhoto !== 'true' ? 'Add a photo.' :
        (file && file.type && supportedTypes.indexOf(file.type) === -1 ? 'Choose a JPG, PNG, GIF, or WebP image.' : '');
      check(photo, !!photoMessage, photoMessage, number, errors);
    });

    if (!errors.length) return;
    event.preventDefault();
    event.stopPropagation();
    list.replaceChildren();
    errors.forEach(function (error) {
      var li = document.createElement('li');
      var link = document.createElement('a');
      link.href = '#' + error.field.id;
      link.textContent = 'Item ' + error.number + ': ' + error.message;
      li.appendChild(link);
      list.appendChild(li);
    });
    summary.hidden = false;
    summary.focus();
  }, true);

  function check(field, invalid, message, number, errors) {
    var error = document.getElementById(field.getAttribute('aria-describedby'));
    field.setAttribute('aria-invalid', invalid ? 'true' : 'false');
    error.hidden = !invalid;
    error.textContent = invalid ? message : '';
    if (invalid) errors.push({ field: field, number: number, message: message });
  }
})();
