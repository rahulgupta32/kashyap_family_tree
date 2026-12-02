import '../localization/bs_calendar_labels.dart';
import '../localization/launch_copy.dart';
import '../services/bs_calendar.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../widgets/heritage.dart';
import 'calendar_session_guard.dart';
import 'calendar_event_detail_screen.dart';
import '../services/genealogy_api_service.dart';
import '../services/calendar_time.dart';

class CalendarPeriodScreen extends StatefulWidget {
 final GenealogyApiService api;
 final bool loadCurrentMonth;
 const CalendarPeriodScreen({super.key,required this.api,this.loadCurrentMonth=false});
 @override
 State<CalendarPeriodScreen> createState()=>_CalendarPeriodScreenState();
}
class _CalendarPeriodScreenState extends State<CalendarPeriodScreen> with CalendarSessionGuard<CalendarPeriodScreen>{
 @override
 GenealogyApiService get calendarApi => widget.api;
 int _epoch=0;
 @override
 void clearCalendarSession(){_epoch++;_date.clear();_page=null;_error=calendarSessionChanged;_busy=false;}
 final _date=TextEditingController();
 String _source='AD',_view='MONTH';
 bool _busy=false;
 String? _error;
 Map? _page;
 String get _today {
  final date=nepalWallClock(DateTime.now());
  return '${date.year}-${date.month.toString().padLeft(2,'0')}-${date.day.toString().padLeft(2,'0')}';
 }
 @override
 void initState(){
  super.initState();
  _date.text=_today;
  if(widget.loadCurrentMonth){
   WidgetsBinding.instance.addPostFrameCallback((_){
    if(mounted) _load();
   });
  }
 }
 Future<void> _showToday() async {
  if(!checkCalendarSession() || _busy) return;
  setState(()=>_source='AD');
  await _load(view:'MONTH',date:_today);
 }
 @override
 void dispose(){_date.dispose();super.dispose();}
 void _clear(){if(!checkCalendarSession())return;_epoch++;setState((){_page=null;_error=null;});}
  Future<void> _load({String? view, String? date, String? before}) async {
    if (!checkCalendarSession()) return;
    final epoch = ++_epoch;
    setState(() {
      _view = view ?? _view;
      _date.text = date ?? _date.text;
      _busy = true;
      _page = null;
      _error = null;
    });
    final input = _date.text.trim();
    final bsDate = _source == 'BS' ? BsDay.parse(input) : null;
    final adDate = _source == 'AD' ? DateTime.tryParse(input) : null;
    if (_source == 'BS'
        ? bsDate == null
        : adDate == null ||
            adDate.year < 1900 ||
            adDate.year > 2100 ||
            adDate.toIso8601String().substring(0, 10) != input) {
      setState(() {
        _busy = false;
        _error = _source == 'BS'
            ? context.launchText(
                ne:
                    'उपलब्ध वि.सं. मिति ${context.bsNumber(BsDay.first.year)}–${context.bsNumber(BsDay.last.year)} भित्र YYYY-MM-DD ढाँचामा लेख्नुहोस्।',
                en:
                    'Enter a valid BS date in YYYY-MM-DD format (${BsDay.first.year}–${BsDay.last.year}).')
            : context.launchText(
                ne: 'सन् १९००–२१०० भित्रको मान्य मिति YYYY-MM-DD ढाँचामा लेख्नुहोस्।',
                en: 'Enter a valid Gregorian date in YYYY-MM-DD format (1900–2100).');
      });
      return;
    }
    final query = Uri(queryParameters: {
      'source': _source,
      'view': _view,
      'date': bsDate?.iso ?? input,
      if (before != null) 'before': before
    }).query;
    try {
      final result =
          await widget.api.requestJson('/calendar/period?$query') as Map;
      if (epoch == _epoch && checkCalendarSession()) {
        setState(() => _page = result);
      }
    } catch (_) {
      if (epoch == _epoch && checkCalendarSession()) {
        setState(() => _error = context.launchText(
            ne: 'पात्रो लोड गर्न सकिएन। फेरि प्रयास गर्नुहोस्।',
            en: 'Could not load this period. Try again.'));
      }
    } finally {
      if (epoch == _epoch && checkCalendarSession()) {
        setState(() => _busy = false);
      }
    }
  }

 @override
 Widget build(BuildContext context){
  final items=(_page?['items'] as List?)??[];
  final groups=items.map((e)=>e['displayDate']??'UNDATED').toSet();
  return Scaffold(appBar:AppBar(title:const Text('पात्रो दृश्य (Calendar views)')),body:!calendarSessionCurrent?const Center(child:Text(calendarSessionChanged)):ListView(padding:const EdgeInsets.all(16),children:[
   const HeritageHeading('पारिवारिक पात्रो · Family calendar', subtitle: 'Explore family events and shared traditions.', icon: Icons.calendar_month_outlined),
   const Padding(padding: EdgeInsets.only(bottom:16), child: Text('Nepal time · UTC+05:45. AD and BS dates are shown in their original calendar.', style: TextStyle(color:AppTheme.textMuted,fontSize:12))),
   if(_source=='BS') const Text('BS days are numbered; weekday conversion is unavailable.'),
   DropdownButtonFormField<String>(isExpanded:true,initialValue:_source,key:ValueKey(_source),decoration:const InputDecoration(labelText:'Date source'),items:['AD','BS'].map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:_busy?null:(v){if(!checkCalendarSession())return;_clear();setState((){_source=v!; _date.text=v=='BS' ? BsDay.today()?.iso ?? BsDay.first.iso : _today;});}),
   DropdownButtonFormField<String>(isExpanded:true,initialValue:_view,key:ValueKey(_view),decoration:const InputDecoration(labelText:'Calendar view'),items:const [DropdownMenuItem(value:'DAY',child:Text('दिन (Day)',overflow:TextOverflow.ellipsis)),DropdownMenuItem(value:'MONTH',child:Text('महिना (Month)',overflow:TextOverflow.ellipsis)),DropdownMenuItem(value:'AGENDA',child:Text('कार्यसूची (Agenda for month)',overflow:TextOverflow.ellipsis))],onChanged:_busy?null:(v){if(!checkCalendarSession())return;_clear();setState(()=>_view=v!);}),
   TextField(controller:_date,enabled:!_busy,decoration:const InputDecoration(labelText:'Source date (YYYY-MM-DD)'),onChanged:(_)=>_clear()),
   Wrap(children:[
    TextButton(onPressed:_busy?null:_showToday,child:const Text('आज (Today)')),
    TextButton(onPressed:_busy?null:()=>_load(),child:const Text('Show calendar period')),
   ]),
   if(_error!=null)Text(_error!,style:const TextStyle(color:Colors.red)),
   if(_busy)const Center(child:CircularProgressIndicator()),
   if(_page!=null)...[
    Text("${_page!['period']['source']} · ${_page!['period']['view']} · ${_page!['period']['date']}. Counts cover all currently accessible events; each event page contains at most 50."),
    Wrap(children:[TextButton(onPressed:_page!['period']['previousDate']==null?null:(){if(checkCalendarSession() && !_busy && _page!=null)_load(date:_page!['period']['previousDate'] as String);},child:const Text('Previous calendar period')),TextButton(onPressed:_page!['period']['nextDate']==null?null:(){if(checkCalendarSession() && !_busy && _page!=null)_load(date:_page!['period']['nextDate'] as String);},child:const Text('Next calendar period'))]),
    if(_view=='MONTH') _monthGrid(),
    if((_page!['undatedCount'] as int)>0)Text("Undated Tithi: ${_page!['undatedCount']} events. Conversion unavailable; these events are not assigned to a day."),
    if(items.isEmpty)const Text('No accessible events in this period.'),
    ...groups.map((group)=>Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
     Text(group=='UNDATED'?'Undated Tithi — conversion unavailable':group as String),
     ...items.where((e)=>(e['displayDate']??'UNDATED')==group).map((e)=>Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[TextButton(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>CalendarEventDetailScreen(api:widget.api,eventId:e['id'] as String))),child:Text(e['title'] as String)),Text(e['startsAt']!=null?formatNepalInstant(e['startsAt'] as String):e['solarDate']!=null?"BS: ${e['solarDate']}":"Tithi: ${e['tithiYearBs']} / ${e['tithiMonthBs']} · ${e['tithiPaksha']} ${e['tithiNumber']}"),Text("${e['eventType']} · ${e['lifecycleState']}"),if(e['description']!=null)Text(e['description'] as String)])))),
    ])),
    TextButton(onPressed:_busy?null:()=>_load(),child:const Text('First calendar period page')),
    TextButton(onPressed:_busy||_page!['nextBefore']==null?null:(){if(checkCalendarSession() && !_busy && _page!=null)_load(before:_page!['nextBefore'] as String);},child:const Text('More period events')),
   ],
  ]));
 }
 Widget _monthGrid() {
  final days = _page!['days'] as List;
  final today = _source == 'AD' ? _today : null;
  final first = days.isEmpty ? null : DateTime.tryParse(days.first['date'].toString());
  final offset = _source == 'AD' && first != null ? first.weekday % 7 : 0;
  return Card(child: Padding(padding: const EdgeInsets.all(12), child: LayoutBuilder(builder:(context, constraints) {
   final width = (constraints.maxWidth - 24) / 7;
   return Column(children:[
    if(_source=='AD') Row(children:[for(final name in const ['S','M','T','W','T','F','S']) Expanded(child:Padding(padding:const EdgeInsets.symmetric(vertical:12),child:Text(name,textAlign:TextAlign.center,style:const TextStyle(color:AppTheme.textMuted,fontSize:12))))]),
    Wrap(spacing:4,runSpacing:4,children:[
     for(var i=0;i<offset;i++) SizedBox(width:width,height:60),
     ...days.map((d)=>SizedBox(width:width, child:OutlinedButton(key:ValueKey('calendar-day-${d['date']}'),
      style:OutlinedButton.styleFrom(padding:const EdgeInsets.symmetric(vertical:10,horizontal:1),minimumSize:const Size(0,60),backgroundColor:(d['count'] as num)>0?AppTheme.softPeach:Colors.white),
      onPressed:()=>_load(view:'DAY',date:d['date'] as String),
      child:Column(children:[Text(d['date'].toString().substring(8),style:const TextStyle(fontSize:14,fontWeight:FontWeight.w600)),if(d['date']==today) const Text('Today',style:TextStyle(fontSize:8,fontWeight:FontWeight.bold)),Text("${d['count']} events",style:const TextStyle(fontSize:8))])))),
    ]),
   ]);
  })));
 }

}
