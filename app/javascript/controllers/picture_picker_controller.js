import { Controller } from "@hotwired/stimulus"

// Shows the chosen picture or photo before saving: the group form (groups/_form)
// and the profile photo (avatars/_form).
// Either a ready-made picture is checked or a photo is used, never both.
export default class extends Controller {
  static targets = ["preview", "picture", "file", "fileName"]

  disconnect() {
    this.releasePhoto()
  }

  choosePicture(event) {
    this.fileTarget.value = ""
    this.fileNameTarget.textContent = ""
    this.releasePhoto()
    this.previewTarget.src = event.currentTarget.dataset.url
  }

  choosePhoto() {
    const photo = this.fileTarget.files[0]
    if (!photo) return

    this.pictureTargets.forEach((picture) => { picture.checked = false })
    this.fileNameTarget.textContent = photo.name
    this.releasePhoto()
    this.photoUrl = URL.createObjectURL(photo)
    this.previewTarget.src = this.photoUrl
  }

  // Frees the memory of the last previewed photo.
  releasePhoto() {
    if (this.photoUrl) URL.revokeObjectURL(this.photoUrl)
    this.photoUrl = null
  }
}
