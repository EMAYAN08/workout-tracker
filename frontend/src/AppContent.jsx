import useWidgetSync from './useWidgetSync';
import { confirmAction } from './dialog';
import React, { useEffect, useRef, useState } from 'react';
import {
  View,
  Text,
  Pressable,
  StyleSheet,
  ActivityIndicator,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { BlurView } from 'expo-blur';
import {
  User,
  Database,
  ClipboardList,
  Settings as SettingsIcon,
} from 'lucide-react-native';
import { useWorkout } from './context/WorkoutContext';
import { useTheme } from './context/ThemeContext';
import ActiveWorkout from './components/WorkoutFlow/ActiveWorkout';
import MiniWorkoutTab from './components/WorkoutFlow/MiniWorkoutTab';
import WorkoutSummary from './components/WorkoutFlow/WorkoutSummary';
import Dashboard from './components/Dashboard/Dashboard';
import CustomExercises from './components/CustomExercises/CustomExercises';
import RoutinesMain from './components/Routines/RoutinesMain';
import CalendarView from './components/Calendar/CalendarView';
import WorkoutDetailView from './components/Calendar/WorkoutDetailView';
import Settings from './components/Settings/Settings';
import { AmbientBackdrop } from './components/ui/primitives';
import { fonts, radius, HIT } from './theme';
import { haptic } from './haptics';

function TabPane({ active, children }) {
  return (
    <View
      collapsable={false}
      pointerEvents={active ? 'auto' : 'none'}
      style={
        active
          ? { flex: 1 }
          : { position: 'absolute', left: 0, right: 0, top: 0, bottom: 0, opacity: 0 }
      }
    >
      {children}
    </View>
  );
}

export default function AppContent() {
  const {
    hydrated,
    activeWorkout,
    finishWorkout,
    cancelWorkout,
    unit,
    completedWorkout,
    setCompletedWorkout,
    workoutHistory,
  } = useWorkout();
  const { colors, isDark, tabBarHidden, setTabBarHidden } = useTheme();
  useWidgetSync({ hydrated, workoutHistory, colors });
  const insets = useSafeAreaInsets();
  const styles = makeStyles(colors, isDark);

  const [currentTab, setCurrentTab] = useState('routines');
  const [selectedDate, setSelectedDate] = useState(null);
  const [isFinishing, setIsFinishing] = useState(false);
  const [workoutDocked, setWorkoutDocked] = useState(false);
  const routinesScroll = useRef(null);
  const exercisesScroll = useRef(null);
  const dashboardScroll = useRef(null);
  const settingsScroll = useRef(null);
  const routinesPop = useRef(null);
  const exercisesPop = useRef(null);
  const workoutStartRef = useRef(null);

  useEffect(() => {
    if (!activeWorkout) {
      setWorkoutDocked(false);
      workoutStartRef.current = null;
      return;
    }
    if (workoutStartRef.current !== activeWorkout.startTime) {
      workoutStartRef.current = activeWorkout.startTime;
      setWorkoutDocked(false);
      setTabBarHidden(false);
    }
  }, [activeWorkout]);

  const scrollTabTop = (ref) => {
    const run = () => ref.current?.scrollTo?.({ y: 0, animated: true });
    run();
    requestAnimationFrame(run);
    setTimeout(run, 60);
  };

  const navigateTab = (newTab) => {
    const onThisProfile = newTab === 'dashboard' && (currentTab === 'dashboard' || currentTab === 'calendar' || currentTab === 'workout-detail');
    const same = newTab === currentTab || onThisProfile;
    if (same) {
      haptic('selection');
      if (newTab === 'dashboard' && currentTab !== 'dashboard') setCurrentTab('dashboard');
      if (newTab === 'routines') routinesPop.current?.();
      if (newTab === 'custom_exercises') exercisesPop.current?.();
      const ref =
        newTab === 'routines'
          ? routinesScroll
          : newTab === 'custom_exercises'
            ? exercisesScroll
            : newTab === 'dashboard'
              ? dashboardScroll
              : settingsScroll;
      scrollTabTop(ref);
      return;
    }
    haptic('selection');
    setCurrentTab(newTab);
  };

  if (!hydrated) {
    return (
      <View style={styles.boot}>
        <ActivityIndicator color={colors.accent} size="large" />
      </View>
    );
  }

  const tabs = [
    { id: 'routines', label: 'Routines', Icon: ClipboardList },
    { id: 'custom_exercises', label: 'Exercises', Icon: Database },
    { id: 'dashboard', label: 'Profile', Icon: User },
    { id: 'settings', label: 'Settings', Icon: SettingsIcon },
  ];

  if (completedWorkout) {
    return (
      <View style={styles.root}>
        <WorkoutSummary
          data={completedWorkout}
          onClose={() => setCompletedWorkout(null)}
          unit={unit}
        />
      </View>
    );
  }

  const onProfile = currentTab === 'dashboard' || currentTab === 'calendar' || currentTab === 'workout-detail';
  const showWorkout = !!activeWorkout && !workoutDocked;
  const browsing = !activeWorkout || workoutDocked;
  const navH = 55 + Math.max(insets.bottom, 8);
  const isRestSession = !!activeWorkout && !(activeWorkout.exercises || []).length;

  return (
    <View style={styles.root}>
      <AmbientBackdrop />
      <View style={{ flex: 1, paddingTop: Math.max(insets.top, 8) }}>
      {showWorkout && (
        <View style={styles.workoutBar}>
          <Pressable
            onPress={() => {
              haptic('warning');
              confirmAction(
                'Cancel workout?',
                'This workout will be discarded and nothing will be saved. This cannot be undone.',
                () => cancelWorkout(),
                { confirmLabel: 'Discard workout', destructive: true }
              );
            }}
            style={({ pressed }) => [styles.cancelBtn, pressed && { opacity: 0.7 }]}
          >
            <Text style={styles.cancelText}>Cancel</Text>
          </Pressable>
          <Pressable
            disabled={isFinishing}
            onPress={async () => {
              haptic('success');
              setIsFinishing(true);
              await finishWorkout();
              setIsFinishing(false);
            }}
            accessibilityLabel={isRestSession ? 'Log rest day' : 'Finish workout'}
            style={({ pressed }) => [styles.finishBtn, isFinishing && { opacity: 0.5 }, pressed && { opacity: 0.88 }]}
          >
            {isFinishing && (
              <ActivityIndicator size={14} color={colors.accentFg} style={{ marginRight: 6 }} />
            )}
            <Text style={styles.finishText}>
              {isFinishing ? (isRestSession ? 'Logging...' : 'Finishing...') : isRestSession ? 'Log rest' : 'Finish'}
            </Text>
          </Pressable>
        </View>
      )}

      <View style={[styles.main, workoutDocked && { paddingBottom: 76 }]}>
        {showWorkout ? (
          <ActiveWorkout
            minimized={false}
            onMinimize={() => {
              setWorkoutDocked(true);
              setTabBarHidden(false);
            }}
          />
        ) : (
          <>
        <TabPane active={currentTab === 'routines'}>
          <RoutinesMain scrollRef={routinesScroll} popRef={routinesPop} />
        </TabPane>
        <TabPane active={currentTab === 'custom_exercises'}>
          <CustomExercises scrollRef={exercisesScroll} popRef={exercisesPop} />
        </TabPane>
        <TabPane active={currentTab === 'dashboard'}>
          <Dashboard
            visible={currentTab === 'dashboard'}
            onMapClick={() => navigateTab('calendar')}
            scrollRef={dashboardScroll}
          />
        </TabPane>
        <TabPane active={currentTab === 'settings'}>
          <Settings scrollRef={settingsScroll} />
        </TabPane>
        {currentTab === 'calendar' && (
          <CalendarView
            onDayClick={(date) => {
              setSelectedDate(date);
              navigateTab('workout-detail');
            }}
            onBack={() => navigateTab('dashboard')}
          />
        )}
        {currentTab === 'workout-detail' && (
          <WorkoutDetailView date={selectedDate} onBack={() => navigateTab('calendar')} />
        )}
          </>
        )}
      </View>

      {activeWorkout && workoutDocked ? (
        <MiniWorkoutTab
          bottom={navH + 8}
          onPress={() => {
            haptic('selection');
            setWorkoutDocked(false);
          }}
        />
      ) : null}

      {browsing && !tabBarHidden && (
        <View style={styles.navWrap} pointerEvents="box-none">
          <BlurView intensity={48} tint={isDark ? 'dark' : 'light'} style={styles.navBar}>
            <View style={[styles.navRow, { paddingBottom: Math.max(insets.bottom, 8) }]}>
              {tabs.map((t) => {
                const active = t.id === 'dashboard' ? onProfile : currentTab === t.id;
                return (
                  <Pressable
                    key={t.id}
                    onPress={() => navigateTab(t.id)}
                    style={({ pressed }) => [styles.navItem, pressed && { opacity: 0.6 }]}
                  >
                    <t.Icon
                      size={22}
                      color={active ? colors.accent : colors.textSubtle}
                      strokeWidth={active ? 2.4 : 1.8}
                    />
                    <Text style={[styles.navLabel, active && { color: colors.accent }]}>{t.label}</Text>
                  </Pressable>
                );
              })}
            </View>
          </BlurView>
        </View>
      )}
      </View>
    </View>
  );
}

function makeStyles(colors, isDark) {
  return StyleSheet.create({
    boot: { flex: 1, backgroundColor: colors.background, alignItems: 'center', justifyContent: 'center' },
    root: { flex: 1, backgroundColor: colors.background, overflow: 'hidden' },
    workoutBar: {
      flexDirection: 'row',
      alignItems: 'center',
      gap: 8,
      paddingHorizontal: 16,
      paddingBottom: 10,
      backgroundColor: colors.background,
    },
    cancelBtn: {
      flex: 1,
      minHeight: HIT,
      paddingHorizontal: 16,
      borderRadius: radius.sm,
      alignItems: 'center',
      justifyContent: 'center',
      backgroundColor: 'transparent',
      borderWidth: 1,
      borderColor: colors.borderStrong,
    },
    cancelText: { color: colors.text, fontFamily: fonts.semibold, fontSize: 17 },
    finishBtn: {
      flex: 1,
      backgroundColor: colors.accent,
      paddingHorizontal: 16,
      minHeight: HIT,
      borderRadius: radius.sm,
      flexDirection: 'row',
      alignItems: 'center',
      justifyContent: 'center',
    },
    finishText: { color: colors.accentFg, fontFamily: fonts.semibold, fontSize: 17 },
    main: { flex: 1, maxWidth: 520, width: '100%', alignSelf: 'center', overflow: 'hidden', position: 'relative' },
    workoutHidden: {
      position: 'absolute',
      left: 0,
      right: 0,
      top: 0,
      bottom: 0,
      opacity: 0,
      zIndex: 0,
    },
    navWrap: {
      position: 'absolute',
      left: 0,
      right: 0,
      bottom: 0,
    },
    navBar: {
      backgroundColor: isDark ? 'rgba(12,12,12,0.55)' : 'rgba(244,242,236,0.62)',
      overflow: 'hidden',
    },
    navRow: {
      flexDirection: 'row',
      justifyContent: 'space-around',
      alignItems: 'flex-start',
      paddingTop: 6,
      minHeight: 49,
    },
    navItem: { alignItems: 'center', justifyContent: 'center', flex: 1, minHeight: 49, gap: 2 },
    navLabel: { color: colors.textSubtle, fontFamily: fonts.medium, fontSize: 10, letterSpacing: 0.12 },
  });
}
