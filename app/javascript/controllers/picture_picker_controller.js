import { Controller } from "@hotwired/stimulus"

// Shows the chosen picture or photo before saving: the group form (groups/_form)
// and the profile photo (avatars/_form).
// Either a ready-made picture is checked or a photo is used, never both.
// The preview is an <img> (avatars: pictures carry data-url) or a box (groups: each picture's
// label holds a <template data-picture-picker-band> with the band to show).
export default class extends Controller {
  static targets = ["preview", "picture", "file", "fileName"]

  disconnect() {
    this.releasePhoto()
  }

  choosePicture(event) {
    this.fileTarget.value = ""
    this.fileNameTarget.textContent = ""
    this.releasePhoto()

    const picture = event.currentTarget
    if (picture.dataset.url) {
      this.previewTarget.src = picture.dataset.url
    } else {
      const band = document.querySelector(`label[for="${picture.id}"] template[data-picture-picker-band]`)
      if (band) this.previewTarget.replaceChildren(band.content.cloneNode(true))
    }
  }

  choosePhoto() {
    const photo = this.fileTarget.files[0]
    if (!photo) return

    this.pictureTargets.forEach((picture) => { picture.checked = false })
    this.fileNameTarget.textContent = photo.name
    this.releasePhoto()
    this.photoUrl = URL.createObjectURL(photo)
    this.showPhoto(this.photoUrl)
  }

  showPhoto(url) {
    if (this.previewTarget.tagName === "IMG") {
      this.previewTarget.src = url
    } else {
      const box = document.createElement("div")
      box.className = "group-band group-band--banner group-band--photo"
      const img = document.createElement("img")
      img.className = "group-band__photo"
      img.alt = ""
      img.src = url
      box.append(img)
      this.previewTarget.replaceChildren(box)
    }
  }

  // Frees the memory of the last previewed photo.
  releasePhoto() {
    if (this.photoUrl) URL.revokeObjectURL(this.photoUrl)
    this.photoUrl = null
  }
}
