import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/atlas_model.dart';
import 'package:vikneshrajd/atlas_appearance.dart';
import 'package:vikneshrajd/ledger_data.dart';
import 'package:vikneshrajd/scholar_store.dart';
import 'package:vikneshrajd/moments_store.dart';
import 'package:vikneshrajd/horizon_store.dart';

void main() {
  test('month grid starts Monday, handles leap year and year rollover', () {
    final grid = atlasMonth(DateTime(2024, 2));
    expect(grid.first.weekday, DateTime.monday);
    expect(grid.where((d) => d.month == 2).length, 29);
    expect(grid.length % 7, 0);
    expect(atlasMonth(DateTime(2026, 12)).last.year, 2027);
  });
  test('calendar reads scheduler, task, journal, goal and finance records', () {
    final day = DateTime(2026, 12, 17, 12, 30);
    final items = atlasItems(
      organiser: const [
        OrganiserItem(
          id: 'o',
          kind: 'Event',
          title: 'Class',
          date: '2026-12-17',
          time: '09:00',
        ),
      ],
      entries: const [
        Entry(
          title: 'Coffee',
          category: 'Food',
          date: '2026-12-17',
          paise: 5000,
          income: false,
        ),
      ],
      scholar: ScholarData(
        tasks: [
          ScholarTask(id: 's', title: 'Study', due: day.millisecondsSinceEpoch),
        ],
      ),
      moments: const MomentsData(
        entries: [MomentEntry(day: '2026-12-17', title: 'Memory')],
      ),
      horizon: const HorizonData(
        goals: [HorizonGoal(id: 'g', title: 'Project', deadline: '2026-12-17')],
      ),
      birthday: '2004-02-29',
      year: 2026,
    );
    final index = atlasIndex(items, atlasSources.toSet());
    expect(index['2026-12-17']!.length, 5);
    expect(index['2026-12-17']!.first.title, 'Class');
    expect(index['2026-02-28']!.single.title, 'Your birthday');
    expect(
      atlasIndex(items, {'Horizon'})['2026-12-17']!.single.title,
      'Project',
    );
    expect(atlasIndex(items, {'Scholar'})['2026-12-17']!.single.time, '12:30');
  });
  test('appearance preferences round trip and reject unknown palette', () {
    const style = AtlasStyle(palette: 'Jade', glass: false);
    expect(AtlasStyle.decode(style.encode()).palette, 'Jade');
    expect(AtlasStyle.decode(style.encode()).glass, isFalse);
    expect(
      () => AtlasStyle.decode('{"version":1,"palette":"unknown","glass":true}'),
      throwsFormatException,
    );
    expect(AtlasStyle.palettes.length, greaterThanOrEqualTo(36));
  });
  test('palettes change primary while dark canvas stays black', () {
    final base = ThemeData(useMaterial3: true, brightness: Brightness.dark);
    final jade = AtlasAppearance.apply(
      base,
      true,
      const AtlasStyle(palette: 'Jade'),
    );
    final sapphire = AtlasAppearance.apply(
      base,
      true,
      const AtlasStyle(palette: 'Sapphire'),
    );
    expect(jade.colorScheme.primary, isNot(sapphire.colorScheme.primary));
    expect(jade.scaffoldBackgroundColor, Colors.black);
    expect(jade.colorScheme.error, base.colorScheme.error);
  });
  test('Midnight glass has distinct blue elevated surfaces and readable foreground', () {
    const choice = AtlasStyle(palette: 'Midnight glass');
    final dark = AtlasAppearance.apply(
      ThemeData(brightness: Brightness.dark),
      true,
      choice,
    );
    final light = AtlasAppearance.apply(
      ThemeData(brightness: Brightness.light),
      false,
      choice,
    );
    expect(dark.scaffoldBackgroundColor, Colors.black);
    expect(dark.colorScheme.surfaceContainerHighest, const Color(0xFF192B46));
    expect(dark.colorScheme.outlineVariant, const Color(0xFF304B72));
    expect(light.scaffoldBackgroundColor, const Color(0xFFF5F5F7));
    final fg = dark.colorScheme.onSurface.computeLuminance();
    final bg = dark.colorScheme.surfaceContainerHighest.computeLuminance();
    expect((fg + .05) / (bg + .05), greaterThan(4.5));
    expect(AtlasStyle.decode(choice.encode()).palette, choice.palette);
  });
}
