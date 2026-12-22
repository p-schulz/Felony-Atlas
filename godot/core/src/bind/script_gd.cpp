#ifndef WEB_ENABLED
#include "script_gd.h"
#include "../../thirdparty/quickjs/quickjs.h"
#include <cstring>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace osmcore {

static const size_t STACK = 400 * 1024;      // threads have 512 KB at least (macOS)

static int interrupt(JSRuntime *, void *self) { return static_cast<OsmScript *>(self)->cancelled(); }

static String text_of(JSContext *c, JSValueConst v) {
	const char *s = JS_ToCString(c, v);
	const String out = s ? String::utf8(s) : String("?");
	if (s) JS_FreeCString(c, s);
	return out;
}
// An error with the place it came from.
static String error_of(JSContext *c, JSValueConst e) {
	String out = text_of(c, e);
	if (JS_IsObject(e)) {
		JSValue st = JS_GetPropertyStr(c, e, "stack");
		if (JS_IsString(st)) out += "\n" + text_of(c, st);
		JS_FreeValue(c, st);
	}
	return out;
}
static String thrown(JSContext *c) {
	JSValue e = JS_GetException(c);
	const String s = error_of(c, e);
	JS_FreeValue(c, e);
	return s;
}

static bool read_files(JSContext *c, JSValueConst list, Dictionary &out) {
	int64_t n = 0;
	if (JS_GetLength(c, list, &n) < 0) return false;
	for (int64_t i = 0; i < n; i++) {
		JSValue f = JS_GetPropertyInt64(c, list, i), name = JS_GetPropertyStr(c, f, "name"), data = JS_GetPropertyStr(c, f, "data");
		PackedByteArray b;
		size_t len = 0;
		bool ok = false;
		if (JS_IsString(data)) {
			if (const char *s = JS_ToCStringLen(c, &len, data)) { b.resize(int64_t(len)); std::memcpy(b.ptrw(), s, len); JS_FreeCString(c, s); ok = true; }
		} else if (const uint8_t *p = JS_GetUint8Array(c, &len, data)) { b.resize(int64_t(len)); std::memcpy(b.ptrw(), p, len); ok = true; }
		if (ok) out[text_of(c, name)] = b;
		JS_FreeValue(c, data); JS_FreeValue(c, name); JS_FreeValue(c, f);
		if (!ok) return false;
	}
	return true;
}

Dictionary OsmScript::run(const String &source, const String &command, const String &options, const PackedByteArray &text) {
	Dictionary out;
	JSRuntime *rt = JS_NewRuntime();
	ERR_FAIL_NULL_V(rt, out);
	JS_SetMaxStackSize(rt, STACK);
	JS_SetGCThreshold(rt, size_t(1) << 30);   // reference counting frees nearly all; the cycle search only costs time
	JS_SetInterruptHandler(rt, interrupt, this);
	JSContext *c = JS_NewContext(rt);
	JS_AddPerformance(c);
	const CharString src = source.utf8(), cmd = command.utf8(), opt = options.utf8();
	JSValue v = JS_Eval(c, src.get_data(), size_t(src.length()), "generator.js", JS_EVAL_TYPE_GLOBAL);
	JSValue result = JS_UNDEFINED;
	bool ok = !JS_IsException(v);
	JS_FreeValue(c, v);
	if (ok) {
		JSValue g = JS_GetGlobalObject(c), fn = JS_GetPropertyStr(c, g, "felony");
		JSValue args[3] = { JS_NewStringLen(c, cmd.get_data(), size_t(cmd.length())), JS_NewStringLen(c, opt.get_data(), size_t(opt.length())), JS_NewStringLen(c, reinterpret_cast<const char *>(text.ptr()), size_t(text.size())) };
		result = JS_Call(c, fn, g, 3, args);
		for (JSValue &a : args) JS_FreeValue(c, a);
		JS_FreeValue(c, fn); JS_FreeValue(c, g);
		ok = !JS_IsException(result);
	}
	if (ok) {
		// The promise settles by running the jobs it queued: there is no I/O to wait for.
		JSContext *job;
		int r;
		while ((r = JS_ExecutePendingJob(rt, &job)) > 0) {}
		ok = r == 0;
	}
	if (stop) out["error"] = "cancelled";
	else if (!ok) out["error"] = thrown(c);
	else {
		JSValue files = JS_PromiseResult(c, result);
		const JSPromiseStateEnum state = JS_PromiseState(c, result);
		Dictionary d;
		if (state == JS_PROMISE_REJECTED) out["error"] = error_of(c, files);
		else if (state != JS_PROMISE_FULFILLED) out["error"] = "The generator did not finish";
		else if (!read_files(c, files, d)) out["error"] = thrown(c);
		else out["files"] = d;
		JS_FreeValue(c, files);
	}
	JS_FreeValue(c, result);
	JS_FreeContext(c);
	JS_FreeRuntime(rt);
	return out;
}

void OsmScript::_bind_methods() {
	ClassDB::bind_method(D_METHOD("run", "source", "command", "options", "text"), &OsmScript::run);
	ClassDB::bind_method(D_METHOD("cancel"), &OsmScript::cancel);
}

} // namespace osmcore
#endif
