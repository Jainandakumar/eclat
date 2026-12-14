module ImagePreviewHelper
  def image_preview_tag(thumbnail, original, alt:, **image_options)
    link_to rails_blob_path(original, disposition: 'inline'),
            class: 'image-preview-trigger', target: '_blank', rel: 'noopener',
            data: { image_preview: true, turbolinks: false },
            aria: { label: "Preview #{alt}" } do
      image_tag(thumbnail, **image_options, alt: alt)
    end
  end
end
