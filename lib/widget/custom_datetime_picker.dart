import 'package:flutter/material.dart';

class CustomDateTimePicker extends StatefulWidget {
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final TimeOfDay? initialStartTime;
  final TimeOfDay? initialEndTime;
  final void Function(DateTime startDate, DateTime endDate, TimeOfDay startTime, TimeOfDay endTime)? onDone;
  final VoidCallback? onCancel;

  const CustomDateTimePicker({
    super.key,
    this.initialStartDate,
    this.initialEndDate,
    this.initialStartTime,
    this.initialEndTime,
    this.onDone,
    this.onCancel,
  });

  @override
  State<CustomDateTimePicker> createState() => _CustomDateTimePickerState();
}

class _CustomDateTimePickerState extends State<CustomDateTimePicker> {
  late DateTime _focusedMonth;
  late DateTime _selectedStartDate;
  late DateTime _selectedEndDate;
  late TimeOfDay _selectedStartTime;
  late TimeOfDay _selectedEndTime;
  bool _selectingStart = true;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _focusedMonth = DateTime(now.year, now.month);
    _selectedStartDate = widget.initialStartDate ?? now;
    _selectedEndDate = widget.initialEndDate ?? now;
    _selectedStartTime = widget.initialStartTime ?? TimeOfDay(hour: 10, minute: 30);
    _selectedEndTime = widget.initialEndTime ?? TimeOfDay(hour: 17, minute: 30);
  }

  void _onDayTap(DateTime day) {
    setState(() {
      if (_selectingStart) {
        _selectedStartDate = day;
        if (_selectedEndDate.isBefore(day)) {
          _selectedEndDate = day;
        }
        _selectingStart = false;
      } else {
        if (day.isBefore(_selectedStartDate)) {
          _selectedStartDate = day;
        }
        _selectedEndDate = day;
        _selectingStart = true;
      }
    });
  }

  void _onPrevMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
    });
  }

  void _onNextMonth() {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
    });
  }

  Widget _buildTimeChip(TimeOfDay time, bool selected, VoidCallback onTap) {
    final period = time.period == DayPeriod.am ? 'am' : 'pm';
    final hour = time.hourOfPeriod == 0 ? 12 : time.hourOfPeriod;
    final min = time.minute.toString().padLeft(2, '0');
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF23A6B7) : Colors.white,
          border: Border.all(color: selected ? const Color(0xFF23A6B7) : Colors.black26, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.access_time, size: 18, color: Colors.black54),
            const SizedBox(width: 6),
            Text('$hour : $min', style: TextStyle(fontWeight: FontWeight.bold, color: selected ? Colors.white : Colors.black, fontSize: 16)),
            const SizedBox(width: 4),
            Text(period, style: TextStyle(fontWeight: FontWeight.bold, color: selected ? Colors.white : Colors.black, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Future<void> _pickTime(bool isStart) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _selectedStartTime : _selectedEndTime,
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _selectedStartTime = picked;
        } else {
          _selectedEndTime = picked;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(_focusedMonth.year, _focusedMonth.month);
    final firstWeekday = DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday;
    final startOffset = (firstWeekday % 7);
    final totalCells = daysInMonth + startOffset;
    final weeks = (totalCells / 7).ceil();

    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Container(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Time', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildTimeChip(_selectedStartTime, _selectingStart, () async {
                      await _pickTime(true);
                      setState(() => _selectingStart = true);
                    }),
                    const SizedBox(width: 16),
                    _buildTimeChip(_selectedEndTime, !_selectingStart, () async {
                      await _pickTime(false);
                      setState(() => _selectingStart = false);
                    }),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left),
                      onPressed: _onPrevMonth,
                    ),
                    Text(
                      '${_monthName(_focusedMonth.month)} ${_focusedMonth.year}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right),
                      onPressed: _onNextMonth,
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final d in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
                      Expanded(
                        child: Center(
                          child: Text(d, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                // Calendar grid
                SizedBox(
                  height: 6 * 36,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 0,
                      crossAxisSpacing: 0,
                      childAspectRatio: 1,
                    ),
                    itemCount: weeks * 7,
                    itemBuilder: (context, i) {
                      final dayNum = i - startOffset + 1;
                      final isInMonth = dayNum > 0 && dayNum <= daysInMonth;
                      final day = isInMonth ? DateTime(_focusedMonth.year, _focusedMonth.month, dayNum) : null;
                      final isSelected = day != null && !day.isBefore(_selectedStartDate) && !day.isAfter(_selectedEndDate);
                      final isStart = day != null && day.isAtSameMomentAs(_selectedStartDate);
                      final isEnd = day != null && day.isAtSameMomentAs(_selectedEndDate);
                      final isToday = day != null && DateUtils.isSameDay(day, DateTime.now());
                      return Center(
                        child: day == null
                            ? const SizedBox.shrink()
                            : GestureDetector(
                                onTap: () => _onDayTap(day),
                                child: Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isStart || isEnd
                                        ? const Color(0xFFE86B2A)
                                        : isSelected
                                            ? const Color(0xFFE86B2A).withOpacity(0.18)
                                            : Colors.transparent,
                                    borderRadius: BorderRadius.horizontal(
                                      left: isStart ? const Radius.circular(16) : Radius.zero,
                                      right: isEnd ? const Radius.circular(16) : Radius.zero,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '${day.day}',
                                      style: TextStyle(
                                        color: isStart || isEnd
                                            ? Colors.white
                                            : isInMonth
                                                ? Colors.black
                                                : Colors.black26,
                                        fontWeight: isStart || isEnd ? FontWeight.bold : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    OutlinedButton(
                      onPressed: widget.onCancel ?? () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF23A6B7)),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                      child: const Text('Cancel', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
                    ),
                    ElevatedButton(
                      onPressed: () {
                        widget.onDone?.call(_selectedStartDate, _selectedEndDate, _selectedStartTime, _selectedEndTime);
                        Navigator.pop(context);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF23A6B7),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                      ),
                      child: const Text('Done', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _monthName(int month) {
    const months = [
      '', 'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    return months[month];
  }
}
