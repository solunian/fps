class_name NetworkDiagnostics
extends RefCounted

var packets_sent: int = 0
var packets_received: int = 0
var bytes_sent_est: int = 0
var bytes_recv_est: int = 0
var snapshot_rate_hz: float = 0.0
var tick_rate_hz: float = 60.0
var reconcile_error_m: float = 0.0
var reconcile_count: int = 0
var pending_inputs: int = 0
var ping_ms: int = 0
var jitter_ms: float = 0.0
var packet_loss_pct: float = 0.0
var interp_delay_ms: float = 50.0
var _snap_counter: int = 0
var _accum_time: float = 0.0
var _kbps_out: float = 0.0
var _kbps_in: float = 0.0

func record_send(est_bytes: int) -> void:
	packets_sent += 1
	bytes_sent_est += est_bytes

func record_recv(est_bytes: int, is_snapshot: bool = false) -> void:
	packets_received += 1
	bytes_recv_est += est_bytes
	if is_snapshot:
		_snap_counter += 1

func update(delta: float) -> void:
	_accum_time += delta
	if _accum_time >= 1.0:
		snapshot_rate_hz = float(_snap_counter) / _accum_time
		_kbps_out = (float(bytes_sent_est) * 8.0 / 1000.0) / _accum_time
		_kbps_in = (float(bytes_recv_est) * 8.0 / 1000.0) / _accum_time
		_snap_counter = 0
		bytes_sent_est = 0
		bytes_recv_est = 0
		_accum_time = 0.0

func get_summary() -> String:
	return "PING: %dms | JIT: %.0fms | LOSS: %.1f%%\nTICK: %dHz | SNAP: %.0fHz | INT: %.0fms\nNET: %.1f/%.1f kbps | err %.3fm | c%d p%d" % [
		ping_ms, jitter_ms, packet_loss_pct,
		int(tick_rate_hz), snapshot_rate_hz, interp_delay_ms,
		_kbps_out, _kbps_in,
		reconcile_error_m, reconcile_count, pending_inputs,
	]
