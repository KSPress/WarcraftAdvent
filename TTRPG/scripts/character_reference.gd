extends RefCounted

const LIMIT := 3
const MAX_INPUT := 12 * 1024 * 1024
const MAX_EDGE := 768
const FILTERS := ["*.png,*.jpg,*.jpeg,*.webp;Reference images;image/png,image/jpeg,image/webp"]

const WEB_PICKER := """
window.waPickReference = (done, limit) => {
	const input = document.createElement('input');
	input.type = 'file';
	input.accept = 'image/png,image/jpeg,image/webp';
	input.setAttribute('aria-label', 'Choose character reference');
	input.hidden = true;
	document.body.append(input);
	input.addEventListener('cancel', () => input.remove(), {once: true});
	input.addEventListener('change', () => {
		const image = input.files[0];
		input.remove();
		if (!image) return;
		if (image.size > limit) { done('', 'Image must be 12 MB or smaller.'); return; }
		const reader = new FileReader();
		reader.onload = () => done(reader.result.split(',')[1], '');
		reader.onerror = () => done('', 'The image could not be opened.');
		reader.readAsDataURL(image);
	}, {once: true});
	input.click();
};
"""

var web_callback: JavaScriptObject
var current_data := ""
var current_preview: Texture2D

func pick(owner: Control, receive: Callable) -> void:
	if OS.has_feature("web"):
		if web_callback:
			JavaScriptBridge.eval("document.querySelector('input[aria-label=\"Choose character reference\"]')?.remove()")
		web_callback = JavaScriptBridge.create_callback(func(args: Array) -> void:
			var encoded := str(args[0])
			receive.call_deferred(Marshalls.base64_to_raw(encoded) if not encoded.is_empty() else PackedByteArray(), str(args[1])))
		JavaScriptBridge.eval(WEB_PICKER)
		var window := JavaScriptBridge.get_interface("window")
		window.waPickReference(web_callback, MAX_INPUT)
		return
	var dialog := FileDialog.new()
	dialog.title = "Choose character reference"
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.use_native_dialog = true
	dialog.filters = FILTERS
	dialog.file_selected.connect(func(path: String) -> void:
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			receive.call(PackedByteArray(), "The image could not be opened.")
		elif file.get_length() > MAX_INPUT:
			receive.call(PackedByteArray(), "Image must be 12 MB or smaller.")
		else:
			receive.call(file.get_buffer(file.get_length()), "")
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	owner.add_child(dialog)
	dialog.popup_centered_ratio(0.85)

static func encode(bytes: PackedByteArray) -> String:
	if bytes.is_empty() or bytes.size() > MAX_INPUT:
		return ""
	var image := Image.new()
	var error := ERR_FILE_UNRECOGNIZED
	if bytes.size() >= 12 and bytes[0] == 0x89 and bytes[1] == 0x50:
		error = image.load_png_from_buffer(bytes)
	elif bytes.size() >= 12 and bytes[0] == 0xff and bytes[1] == 0xd8:
		error = image.load_jpg_from_buffer(bytes)
	elif bytes.size() >= 12 and bytes.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(bytes)
	if error != OK or image.is_empty():
		return ""
	var scale := float(MAX_EDGE) / maxi(image.get_width(), image.get_height())
	if scale < 1.0:
		image.resize(maxi(1, roundi(image.get_width() * scale)), maxi(1, roundi(image.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	return Marshalls.raw_to_base64(image.save_webp_to_buffer(true, 0.84))

func preview(encoded: String) -> Texture2D:
	if encoded != current_data:
		current_data = encoded
		current_preview = null
		var image := Image.new()
		if not encoded.is_empty() and image.load_webp_from_buffer(Marshalls.base64_to_raw(encoded)) == OK:
			current_preview = ImageTexture.create_from_image(image)
	return current_preview
