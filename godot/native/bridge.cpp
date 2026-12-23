// MWApple: one small class the game can talk to. send(text) hands a JSON request to the platform part,
// poll() gives back the next JSON answer or "". Written against Godot's plain C interface, so it needs
// no other library. The platform part is apple.mm on iPhone and stand_in.cpp in the tests.
#include "bridge.h"
#include <cstdint>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <mutex>
#include <string>
#include "gdextension_interface.h"

namespace {

std::mutex lock_;
std::deque<std::string> answers_;

struct Str { uint64_t p = 0; };       // Godot keeps String and StringName in one pointer

GDExtensionClassLibraryPtr lib;
GDExtensionInterfaceStringNewWithUtf8Chars str_new;
GDExtensionInterfaceStringToUtf8Chars str_get;
GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
GDExtensionPtrDestructor str_free, name_free;
GDExtensionInterfaceClassdbConstructObject2 construct;
GDExtensionInterfaceObjectSetInstance set_instance;
GDExtensionVariantFromTypeConstructorFunc to_variant;
GDExtensionTypeFromVariantConstructorFunc from_variant;

struct Name {
	Str s;
	explicit Name(const char *t) { name_new(&s, t, false); }
	~Name() { name_free(&s); }
};

std::string text_of(GDExtensionConstStringPtr s) {
	GDExtensionInt n = str_get(s, nullptr, 0);
	std::string o((size_t)n, '\0');
	if (n > 0) str_get(s, &o[0], n);
	return o;
}

GDExtensionObjectPtr create(void *, GDExtensionBool) {
	Name parent("Object"), me("MWApple");
	GDExtensionObjectPtr o = construct(&parent.s);
	set_instance(o, &me.s, malloc(1));
	return o;
}

void destroy(void *, GDExtensionClassInstancePtr i) { free(i); }

std::string next() {
	std::lock_guard<std::mutex> g(lock_);
	if (answers_.empty()) return "";
	std::string s = answers_.front();
	answers_.pop_front();
	return s;
}

void send_call(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr, GDExtensionCallError *e) {
	if (n != 1) { e->error = GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS; e->expected = 1; return; }
	Str s;
	from_variant(&s, const_cast<GDExtensionVariantPtr>(a[0]));
	mw_send(text_of(&s).c_str());
	str_free(&s);
	e->error = GDEXTENSION_CALL_OK;
}

void send_ptr(void *, GDExtensionClassInstancePtr, const GDExtensionConstTypePtr *a, GDExtensionTypePtr) { mw_send(text_of(a[0]).c_str()); }

void poll_call(void *, GDExtensionClassInstancePtr, const GDExtensionConstVariantPtr *, GDExtensionInt, GDExtensionVariantPtr r, GDExtensionCallError *e) {
	Str s;
	str_new(&s, next().c_str());
	to_variant(r, &s);
	str_free(&s);
	e->error = GDEXTENSION_CALL_OK;
}

void poll_ptr(void *, GDExtensionClassInstancePtr, const GDExtensionConstTypePtr *, GDExtensionTypePtr r) {
	str_free(r);
	str_new(r, next().c_str());
}

void method(const char *name, GDExtensionClassMethodCall call, GDExtensionClassMethodPtrCall ptr, bool takes, GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg) {
	Name me("MWApple"), n(name), arg("text"), none("");
	Str hint;
	str_new(&hint, "");
	GDExtensionPropertyInfo p{};
	p.type = GDEXTENSION_VARIANT_TYPE_STRING;
	p.name = &arg.s;
	p.class_name = &none.s;
	p.hint_string = &hint;
	p.usage = 6;
	GDExtensionClassMethodArgumentMetadata meta = GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE;
	GDExtensionClassMethodInfo m{};
	m.name = &n.s;
	m.call_func = call;
	m.ptrcall_func = ptr;
	m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	m.has_return_value = !takes;
	m.return_value_info = &p;
	m.return_value_metadata = meta;
	m.argument_count = takes ? 1 : 0;
	m.arguments_info = &p;
	m.arguments_metadata = &meta;
	reg(lib, &me.s, &m);
	str_free(&hint);
}

GDExtensionInterfaceGetProcAddress get;

void up(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Name me("MWApple"), parent("Object");
	GDExtensionClassCreationInfo4 c{};
	c.is_exposed = true;
	c.create_instance_func = create;
	c.free_instance_func = destroy;
	((GDExtensionInterfaceClassdbRegisterExtensionClass4)get("classdb_register_extension_class4"))(lib, &me.s, &parent.s, &c);
	auto reg = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	method("send", send_call, send_ptr, true, reg);
	method("poll", poll_call, poll_ptr, false, reg);
	mw_start();
}

void down(void *, GDExtensionInitializationLevel level) {
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Name me("MWApple");
	((GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class"))(lib, &me.s);
}

} // namespace

void mw_answer(const char *json) {
	std::lock_guard<std::mutex> g(lock_);
	answers_.push_back(json);
}

extern "C" __attribute__((visibility("default"), used)) GDExtensionBool mergeworks_apple_init(GDExtensionInterfaceGetProcAddress p_get, GDExtensionClassLibraryPtr p_lib, GDExtensionInitialization *r) {
	get = p_get;
	lib = p_lib;
	str_new = (GDExtensionInterfaceStringNewWithUtf8Chars)get("string_new_with_utf8_chars");
	str_get = (GDExtensionInterfaceStringToUtf8Chars)get("string_to_utf8_chars");
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	auto freer = (GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor");
	str_free = freer(GDEXTENSION_VARIANT_TYPE_STRING);
	name_free = freer(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	construct = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
	to_variant = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	from_variant = ((GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	r->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	r->initialize = up;
	r->deinitialize = down;
	return true;
}
