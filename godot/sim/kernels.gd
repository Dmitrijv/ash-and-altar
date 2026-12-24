extends RefCounted

# Play.cmd and source-only checkouts can run without the optional Windows build.
static var native: Object = ClassDB.instantiate(&"AshKernels") if ClassDB.class_exists(&"AshKernels") else null
