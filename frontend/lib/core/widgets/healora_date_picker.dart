import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

/// Displays Healora's unified custom calendar picker dialog matching the
/// rounded Light & Dark design (`Select Date`, `< Month [Year v] >`,
/// `S M T W T F S` grid, optional `Clear Date`, `Cancel`, and `Confirm`).
Future<DateTime?> showHealoraDatePicker({
  required BuildContext context,
  required DateTime initialDate,
  required DateTime firstDate,
  required DateTime lastDate,
  String title = 'Select Date',
  VoidCallback? onClear,
}) {
  return showDialog<DateTime>(
    context: context,
    builder: (dlgCtx) => _HealoraDatePickerDialog(
      title: title,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      onClear: onClear,
    ),
  );
}

class _HealoraDatePickerDialog extends StatefulWidget {
  const _HealoraDatePickerDialog({
    required this.title,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    this.onClear,
  });

  final String title;
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final VoidCallback? onClear;

  @override
  State<_HealoraDatePickerDialog> createState() =>
      _HealoraDatePickerDialogState();
}

class _HealoraDatePickerDialogState extends State<_HealoraDatePickerDialog> {
  static const List<String> _weekdays = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

  late DateTime _firstDay;
  late DateTime _lastDay;
  late DateTime _selectedDate;
  late DateTime _displayMonth;
  bool _selectingYear = false;

  static DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  @override
  void initState() {
    super.initState();
    _firstDay = _dateOnly(widget.firstDate);
    _lastDay = _dateOnly(widget.lastDate);
    var init = _dateOnly(widget.initialDate);
    if (init.isBefore(_firstDay)) init = _firstDay;
    if (init.isAfter(_lastDay)) init = _lastDay;
    _selectedDate = init;
    _displayMonth = DateTime(init.year, init.month, 1);
  }

  bool get _canGoPrevMonth =>
      _displayMonth.isAfter(DateTime(_firstDay.year, _firstDay.month, 1));

  bool get _canGoNextMonth =>
      _displayMonth.isBefore(DateTime(_lastDay.year, _lastDay.month, 1));

  void _changeMonth(int delta) {
    final candidate =
        DateTime(_displayMonth.year, _displayMonth.month + delta, 1);
    final minMonth = DateTime(_firstDay.year, _firstDay.month, 1);
    final maxMonth = DateTime(_lastDay.year, _lastDay.month, 1);
    if (candidate.isBefore(minMonth) || candidate.isAfter(maxMonth)) return;
    setState(() => _displayMonth = candidate);
  }

  void _selectYear(int year) {
    var month = _displayMonth.month;
    final minMonth = DateTime(_firstDay.year, _firstDay.month, 1);
    final maxMonth = DateTime(_lastDay.year, _lastDay.month, 1);
    var candidate = DateTime(year, month, 1);
    if (candidate.isBefore(minMonth)) candidate = minMonth;
    if (candidate.isAfter(maxMonth)) candidate = maxMonth;

    final maxDaysInMonth = DateUtils.getDaysInMonth(
      candidate.year,
      candidate.month,
    );
    var newSelected = DateTime(
      candidate.year,
      candidate.month,
      _selectedDate.day.clamp(1, maxDaysInMonth),
    );
    if (newSelected.isBefore(_firstDay)) newSelected = _firstDay;
    if (newSelected.isAfter(_lastDay)) newSelected = _lastDay;

    setState(() {
      _displayMonth = candidate;
      _selectedDate = newSelected;
      _selectingYear = false;
    });
  }

  bool _isDisabled(DateTime day) =>
      day.isBefore(_firstDay) || day.isAfter(_lastDay);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
    final barBg = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF4F7F9);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final yearChipBg =
        isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD6F5EE);
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final daysInMonth =
        DateUtils.getDaysInMonth(_displayMonth.year, _displayMonth.month);
    // DateTime.weekday: Monday=1..Sunday=7 -> Sunday column index = 0.
    final leadingEmpty = _displayMonth.weekday % 7;
    final totalCells = ((leadingEmpty + daysInMonth + 6) ~/ 7) * 7;
    final today = _dateOnly(DateTime.now());

    return Dialog(
      backgroundColor: surfaceColor,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.onClear != null)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onClear?.call();
                      },
                      child: Text(
                        'Clear Date',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: barBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_left_rounded,
                        color: _canGoPrevMonth
                            ? null
                            : subtleText.withValues(alpha: 0.35),
                      ),
                      onPressed: _canGoPrevMonth && !_selectingYear
                          ? () => _changeMonth(-1)
                          : null,
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          DateFormat('MMMM').format(_displayMonth),
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () =>
                              setState(() => _selectingYear = !_selectingYear),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: yearChipBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${_displayMonth.year}',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  _selectingYear
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  size: 16,
                                  color: primaryColor,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.chevron_right_rounded,
                        color: _canGoNextMonth
                            ? null
                            : subtleText.withValues(alpha: 0.35),
                      ),
                      onPressed: _canGoNextMonth && !_selectingYear
                          ? () => _changeMonth(1)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (_selectingYear)
                SizedBox(
                  height: 248,
                  child: GridView.builder(
                    itemCount: _lastDay.year - _firstDay.year + 1,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 2.1,
                    ),
                    itemBuilder: (_, idx) {
                      final year = _lastDay.year - idx;
                      final isSelected = year == _displayMonth.year;
                      return InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _selectYear(year),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor : barBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '$year',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? (isDark
                                      ? AppColors.darkBackground
                                      : Colors.white)
                                  : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                )
              else ...[
                Row(
                  children: [
                    for (final label in _weekdays)
                      Expanded(
                        child: Center(
                          child: Text(
                            label,
                            style: textTheme.labelMedium?.copyWith(
                              color: subtleText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var weekStart = 0; weekStart < totalCells; weekStart += 7)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Row(
                      children: [
                        for (var col = 0; col < 7; col++)
                          Expanded(
                            child: Builder(
                              builder: (_) {
                                final dayNum =
                                    weekStart + col - leadingEmpty + 1;
                                if (dayNum < 1 || dayNum > daysInMonth) {
                                  return const SizedBox(height: 38);
                                }
                                final date = DateTime(
                                  _displayMonth.year,
                                  _displayMonth.month,
                                  dayNum,
                                );
                                final disabled = _isDisabled(date);
                                final isSelected =
                                    date == _selectedDate && !disabled;
                                final isToday = date == today && !disabled;

                                return Center(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(20),
                                    onTap: disabled
                                        ? null
                                        : () => setState(
                                              () => _selectedDate = date,
                                            ),
                                    child: Container(
                                      width: 38,
                                      height: 38,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isSelected ? primaryColor : null,
                                        shape: BoxShape.circle,
                                        border: isToday && !isSelected
                                            ? Border.all(
                                                color: primaryColor,
                                                width: 1.2,
                                              )
                                            : null,
                                      ),
                                      child: Text(
                                        '$dayNum',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: isSelected || isToday
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? (isDark
                                                  ? AppColors.darkBackground
                                                  : Colors.white)
                                              : disabled
                                                  ? subtleText.withValues(
                                                      alpha: 0.32,
                                                    )
                                                  : isToday
                                                      ? primaryColor
                                                      : null,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(46),
                        backgroundColor: primaryColor,
                        foregroundColor:
                            isDark ? AppColors.darkBackground : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(_selectedDate),
                      child: const Text(
                        'Confirm',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
