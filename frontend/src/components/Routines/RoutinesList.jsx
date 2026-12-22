import React, { useState } from 'react';
import { View, Text, Pressable, StyleSheet } from 'react-native';
import { Plus, Play, ClipboardList, Zap, ArrowRight, Ellipsis, Pencil, Copy, Trash2 } from 'lucide-react-native';
import { useWorkout } from '../../context/WorkoutContext';
import { fonts, HIT } from '../../theme';
import { useTheme } from '../../context/ThemeContext';
import { confirmAction } from '../../dialog';
import { haptic } from '../../haptics';
import { ScreenFrame, MuscleTag, cardChrome } from '../ui/primitives';
import { createRoutineColorResolver } from '../../utils/routineColors';

function estimateMinutes(exercises) {
  const sets = (exercises || []).reduce((n, ex) => n + Math.max(1, ex.defaultSets?.length || 1), 0);
  return Math.max(15, Math.round(sets * 2.5));
}

function topGroups(exercises) {
  const counts = new Map();
  (exercises || []).forEach((ex) => {
    const g = ex.muscleGroup || 'other';
    counts.set(g, (counts.get(g) || 0) + 1);
  });
  return [...counts.entries()]
    .sort((a, b) => b[1] - a[1])
    .slice(0, 3)
    .map(([g]) => g);
}

export default function RoutinesList({ onCreateNew, onEdit, scrollRef }) {
  const { routines, deleteRoutine, createRoutine, startWorkoutFromRoutine, startWorkout, activeWorkout } = useWorkout();
  const { colors, isDark } = useTheme();
  const styles = makeStyles(colors, isDark);
  const colorFor = createRoutineColorResolver(routines);
  const [menuId, setMenuId] = useState(null);

  const guardStart = (run) => {
    if (activeWorkout) {
      confirmAction(
        'Replace Active Workout?',
        'You already have a workout in progress. Starting a new one will discard it.',
        run,
        { confirmLabel: 'Start New Workout' }
      );
      return;
    }
    run();
    haptic('success');
  };

  return (
    <ScreenFrame
      title="Routines"
      scrollRef={scrollRef}
      contentStyle={styles.scroll}
      right={
        <Pressable onPress={onCreateNew} style={styles.plus} accessibilityLabel="Create routine">
          <Plus size={18} color={colors.text} strokeWidth={2.6} />
        </Pressable>
      }
    >
      <Pressable
        onPress={() => guardStart(() => startWorkout())}
        style={styles.hero}
        accessibilityLabel="Start empty workout"
      >
        <Zap size={18} color={colors.accentFg} fill={colors.accentFg} />
        <View style={{ flex: 1 }}>
          <Text style={styles.heroTitle}>Start Empty Workout</Text>
          <Text style={styles.heroSub}>Log sets on the fly with zero setup</Text>
        </View>
        <ArrowRight size={20} color={colors.accentFg} strokeWidth={2.4} />
      </Pressable>

      <View style={styles.sectionRow}>
        <Text style={styles.section}>MY ROUTINES</Text>
        {routines.length > 0 ? <Text style={styles.count}>{routines.length}</Text> : null}
      </View>

      {routines.length === 0 ? (
        <View style={styles.empty}>
          <ClipboardList size={36} color={colors.textSubtle} strokeWidth={1.6} />
          <Text style={styles.emptyTitle}>No routines yet</Text>
          <Text style={styles.emptySub}>Build your Push, Pull, Legs split or tap Start Empty Workout above.</Text>
          <Pressable onPress={onCreateNew} style={styles.createBtn}>
            <Plus size={14} color={colors.accent} strokeWidth={2.6} />
            <Text style={styles.createText}>Create Routine</Text>
          </Pressable>
        </View>
      ) : (
        routines.map((routine) => {
          const groups = topGroups(routine.exercises);
          const count = routine.exercises?.length || 0;
          const mins = estimateMinutes(routine.exercises);
          const dot = colorFor(`id:${routine.id}`);
          const open = menuId === routine.id;
          return (
            <Pressable
              key={routine.id}
              onPress={() => onEdit(routine)}
              style={({ pressed }) => [styles.card, pressed && { opacity: 0.94 }]}
              accessibilityRole="button"
              accessibilityLabel={`Edit routine ${routine.name}`}
            >
              <View style={styles.cardTop}>
                <View style={[styles.dot, { backgroundColor: dot, shadowColor: dot }]} />
                <View style={{ flex: 1, minWidth: 0 }}>
                  <Text style={styles.cardName} numberOfLines={1}>{routine.name}</Text>
                  <Text style={styles.cardMeta} numberOfLines={1}>
                    {count === 0 ? 'Active Recovery · Rest Day' : `${count} ${count === 1 ? 'exercise' : 'exercises'} · ~${mins}m`}
                  </Text>
                </View>
                <Pressable
                  onPress={() => guardStart(() => startWorkoutFromRoutine(routine))}
                  style={styles.play}
                  accessibilityLabel={`Start ${routine.name}`}
                >
                  <Play size={14} color={colors.accentFg} fill={colors.accentFg} />
                </Pressable>
              </View>
              <View style={styles.cardBottom}>
                <View style={styles.chips}>
                  {(groups.length ? groups : ['other']).map((cat) => (
                    <MuscleTag key={cat} group={cat} />
                  ))}
                </View>
                <Pressable
                  onPress={() => setMenuId(open ? null : routine.id)}
                  style={styles.more}
                  accessibilityLabel={`More actions for ${routine.name}`}
                >
                  <Ellipsis size={16} color={colors.textMuted} />
                </Pressable>
              </View>
              {open ? (
                <View style={styles.menu}>
                  <Pressable onPress={() => { setMenuId(null); onEdit(routine); }} style={styles.menuRow}>
                    <Pencil size={14} color={colors.text} />
                    <Text style={styles.menuText}>Edit Routine</Text>
                  </Pressable>
                  <Pressable
                    onPress={() => {
                      setMenuId(null);
                      haptic('light');
                      createRoutine({ name: `${routine.name} Copy`, exercises: routine.exercises || [] });
                    }}
                    style={styles.menuRow}
                  >
                    <Copy size={14} color={colors.text} />
                    <Text style={styles.menuText}>Duplicate</Text>
                  </Pressable>
                  <Pressable
                    onPress={() => {
                      setMenuId(null);
                      haptic('warning');
                      confirmAction('Delete Routine?', `Delete "${routine.name}"?`, () => deleteRoutine(routine.id), {
                        confirmLabel: 'Delete',
                      });
                    }}
                    style={styles.menuRow}
                  >
                    <Trash2 size={14} color={colors.danger} />
                    <Text style={[styles.menuText, { color: colors.danger }]}>Delete Routine</Text>
                  </Pressable>
                </View>
              ) : null}
            </Pressable>
          );
        })
      )}
    </ScreenFrame>
  );
}

function makeStyles(colors, isDark) {
  return StyleSheet.create({
    scroll: { paddingHorizontal: 16, paddingBottom: 128, gap: 12 },
    plus: {
      width: 40,
      height: 40,
      borderRadius: 20,
      alignItems: 'center',
      justifyContent: 'center',
      backgroundColor: isDark ? 'rgba(255,255,255,0.08)' : 'rgba(255,255,255,0.62)',
      borderWidth: 1,
      borderColor: isDark ? 'rgba(255,255,255,0.16)' : 'rgba(0,0,0,0.06)',
    },
    hero: {
      minHeight: 72,
      borderRadius: 22,
      backgroundColor: colors.accent,
      flexDirection: 'row',
      alignItems: 'center',
      gap: 12,
      paddingHorizontal: 18,
      paddingVertical: 15,
      shadowColor: colors.accent,
      shadowOpacity: isDark ? 0.45 : 0.28,
      shadowRadius: 16,
      shadowOffset: { width: 0, height: 8 },
      elevation: 8,
    },
    heroTitle: { color: colors.accentFg, fontFamily: fonts.display, fontSize: 18, letterSpacing: -0.3 },
    heroSub: { color: colors.accentFg, fontFamily: fonts.medium, fontSize: 12, opacity: 0.9, marginTop: 2 },
    sectionRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginTop: 6, paddingHorizontal: 2 },
    section: { color: colors.textSubtle, fontFamily: fonts.bold, fontSize: 12, letterSpacing: 1.1 },
    count: { color: colors.textMuted, fontFamily: fonts.bold, fontSize: 12 },
    empty: { ...cardChrome(colors, isDark, 22), padding: 28, alignItems: 'center', gap: 8 },
    emptyTitle: { color: colors.text, fontFamily: fonts.display, fontSize: 20, marginTop: 4 },
    emptySub: { color: colors.textMuted, fontFamily: fonts.regular, fontSize: 15, textAlign: 'center', lineHeight: 21 },
    createBtn: {
      marginTop: 8,
      flexDirection: 'row',
      alignItems: 'center',
      gap: 6,
      paddingHorizontal: 14,
      minHeight: 36,
      borderRadius: 999,
      backgroundColor: isDark ? 'rgba(255,255,255,0.08)' : 'rgba(255,255,255,0.7)',
      borderWidth: 1,
      borderColor: colors.border,
    },
    createText: { color: colors.text, fontFamily: fonts.semibold, fontSize: 15 },
    card: { ...cardChrome(colors, isDark, 22), padding: 16, gap: 14 },
    cardTop: { flexDirection: 'row', alignItems: 'flex-start', gap: 12 },
    dot: { width: 10, height: 10, borderRadius: 5, marginTop: 8, shadowOpacity: 0.45, shadowRadius: 4, shadowOffset: { width: 0, height: 0 } },
    cardName: { color: colors.text, fontFamily: fonts.display, fontSize: 20, letterSpacing: -0.2 },
    cardMeta: { color: colors.textMuted, fontFamily: fonts.medium, fontSize: 13, marginTop: 3 },
    play: {
      width: 38,
      height: 38,
      borderRadius: 19,
      backgroundColor: colors.accent,
      alignItems: 'center',
      justifyContent: 'center',
      shadowColor: colors.accent,
      shadowOpacity: 0.4,
      shadowRadius: 8,
      shadowOffset: { width: 0, height: 3 },
    },
    cardBottom: { flexDirection: 'row', alignItems: 'center', gap: 8 },
    chips: { flex: 1, flexDirection: 'row', flexWrap: 'wrap', gap: 6 },
    more: {
      width: 36,
      height: 32,
      borderRadius: 16,
      alignItems: 'center',
      justifyContent: 'center',
      backgroundColor: isDark ? 'rgba(255,255,255,0.08)' : colors.surface2,
    },
    menu: {
      borderRadius: 14,
      overflow: 'hidden',
      backgroundColor: isDark ? '#161616' : '#FFFFFF',
      borderWidth: 1,
      borderColor: colors.border,
    },
    menuRow: { minHeight: HIT, flexDirection: 'row', alignItems: 'center', gap: 10, paddingHorizontal: 12 },
    menuText: { color: colors.text, fontFamily: fonts.medium, fontSize: 15 },
  });
}
