class_name MobileProfile
extends RefCounted
## Single switch for the phone build. `-- --touch` simulates it on a PC.

static func active() -> bool:
	return OS.has_feature("mobile") or "--touch" in OS.get_cmdline_user_args()
