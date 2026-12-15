import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api_service.dart';
import 'theme.dart';

/// Create or edit a routine (e.g. "Push Day"): a name and a list of exercises.
class RoutineEditorScreen extends StatefulWidget {
  final Map<String, dynamic>? routine;
  const RoutineEditorScreen({Key? key, this.routine}) : super(key: key);

  @override
  State<RoutineEditorScreen> createState() => _RoutineEditorScreenState();
}

class _Row {
  final name = TextEditingController();
  final sets = TextEditingController(text: '3');
  final reps = TextEditingController(text: '10');
  final kg = TextEditingController();
  void dispose() {
    name.dispose();
    sets.dispose();
    reps.dispose();
    kg.dispose();
  }
}

class _RoutineEditorScreenState extends State<RoutineEditorScreen> {
  final _name = TextEditingController();
  final List<_Row> _rows = [];
  bool _saving = false;

  bool get _editing => widget.routine != null;

  @override
  void initState() {
    super.initState();
    final r = widget.routine;
    if (r != null) {
      _name.text = '${r['name']}';
      for (final ex in (r['exercises'] as List)) {
        final row = _Row();
        row.name.text = '${ex['name']}';
        row.sets.text = '${ex['sets']}';
        row.reps.text = '${ex['reps']}';
        if (ex['weight_kg'] != null) row.kg.text = fmtKg(ex['weight_kg']);
        _rows.add(row);
      }
    }
    if (_rows.isEmpty) _rows.add(_Row());
  }

  @override
  void dispose() {
    _name.dispose();
    for (final r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      Forge.snack(context, 'Give the routine a name');
      return;
    }
    final exercises = <Map<String, dynamic>>[];
    for (final r in _rows) {
      final n = r.name.text.trim();
      if (n.isEmpty) continue;
      final sets = int.tryParse(r.sets.text) ?? 3;
      final reps = int.tryParse(r.reps.text) ?? 10;
      final kg = double.tryParse(r.kg.text);
      if (sets < 1 || sets > 20 || reps < 1 || reps > 100) {
        Forge.snack(context, '$n: sets must be 1-20 and reps 1-100');
        return;
      }
      exercises.add({'name': n, 'sets': sets, 'reps': reps, if (kg != null) 'weight_kg': kg});
    }
    if (exercises.isEmpty) {
      Forge.snack(context, 'Add at least one exercise');
      return;
    }
    setState(() => _saving = true);
    final res = await ApiService.saveRoutine(id: widget.routine?['id'], name: name, exercises: exercises);
    if (!mounted) return;
    setState(() => _saving = false);
    if (res['success'] == true) {
      Navigator.pop(context, true);
    } else {
      Forge.snack(context, res['message'] ?? 'Could not save routine');
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Forge.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Forge.border)),
        title: Text('DELETE ROUTINE?', style: Forge.display(22)),
        content: Text('Your past workouts stay. Only the routine goes.', style: Forge.body(14, color: Forge.grey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('CANCEL', style: Forge.display(16, color: Forge.grey))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('DELETE', style: Forge.display(16, color: Forge.red))),
        ],
      ),
    );
    if (ok != true) return;
    final done = await ApiService.deleteRoutine(widget.routine!['id']);
    if (!mounted) return;
    if (done) {
      Navigator.pop(context, true);
    } else {
      Forge.snack(context, 'Could not delete routine');
    }
  }

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: Forge.body(13, color: const Color(0xFF666666)),
        isDense: true,
        filled: true,
        fillColor: Forge.field,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      );

  Widget _num(TextEditingController c, String hint, {bool decimal = false}) => TextField(
        controller: c,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.numberWithOptions(decimal: decimal),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(decimal ? r'[0-9.]' : r'[0-9]'))],
        style: Forge.body(14),
        cursorColor: Forge.white,
        decoration: _dec(hint),
      );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Forge.bg,
      body: SafeArea(
        child: Column(
          children: [
            ForgeTopBar(
              title: _editing ? 'EDIT ROUTINE' : 'NEW ROUTINE',
              trailing: _editing
                  ? IconButton(icon: const Icon(Icons.delete_outline, color: Forge.grey), onPressed: _delete)
                  : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  TextField(
                    controller: _name,
                    maxLength: 60,
                    style: Forge.display(30, spacing: 2),
                    cursorColor: Forge.white,
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'ROUTINE NAME (E.G. PUSH DAY)',
                      hintStyle: Forge.display(26, color: const Color(0xFF555555)),
                      border: InputBorder.none,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(children: [
                    const Expanded(flex: 5, child: SizedBox()),
                    for (final h in ['SETS', 'REPS', 'KG'])
                      Expanded(flex: 2, child: Center(child: Text(h, style: Forge.display(13, color: Forge.grey)))),
                    const SizedBox(width: 36),
                  ]),
                  const SizedBox(height: 6),
                  for (var i = 0; i < _rows.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Expanded(
                          flex: 5,
                          child: TextField(
                            controller: _rows[i].name,
                            maxLength: 80,
                            style: Forge.body(14),
                            cursorColor: Forge.white,
                            decoration: _dec('Exercise').copyWith(counterText: ''),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: _num(_rows[i].sets, '3')),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: _num(_rows[i].reps, '10')),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: _num(_rows[i].kg, '-', decimal: true)),
                        SizedBox(
                          width: 36,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            icon: const Icon(Icons.close, color: Color(0xFF666666), size: 18),
                            onPressed: _rows.length == 1
                                ? null
                                : () => setState(() => _rows.removeAt(i).dispose()),
                          ),
                        ),
                      ]),
                    ),
                  const SizedBox(height: 4),
                  if (_rows.length < 30)
                    ForgeButton(
                      label: '+ ADD EXERCISE',
                      outlined: true,
                      onTap: () => setState(() => _rows.add(_Row())),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: ForgeButton(label: 'SAVE ROUTINE', loading: _saving, onTap: _save),
            ),
          ],
        ),
      ),
    );
  }
}
