import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../screens/splash_screen.dart';
import '../../screens/main_navigation.dart';
import '../../screens/onboarding_screen.dart';
import '../../features/transactions/presentation/screens/add_edit_transaction_screen.dart';
import '../../screens/notes_screen.dart';
import '../../screens/add_edit_note_screen.dart';
import '../../screens/categories_screen.dart';
import '../../screens/subcategories_screen.dart';
import '../../features/sms_import/presentation/screens/sms_import_screen.dart';
import '../../screens/todos_screen.dart';
import '../../screens/add_edit_todo_screen.dart';
import '../../screens/settings_screen.dart';
import '../../screens/security_screen.dart';
import '../../screens/calculator_screen.dart';
import '../../screens/sync_screen.dart';
import '../../screens/backup_screen.dart';
import '../../screens/feedback_screen.dart';
import '../../screens/help_screen.dart';
import '../../screens/privacy_policy_screen.dart';
import '../../screens/terms_of_service_screen.dart';
import '../../screens/budget_setting_screen.dart';
import '../../screens/reminders_screen.dart';
import '../../screens/add_edit_reminder_screen.dart';
import '../../screens/configuration_screen.dart';
import '../../screens/home_widget_screen.dart';
import '../../models/transaction.dart';
import '../../models/note.dart';
import '../../models/todo.dart';
import '../../models/reminder.dart';
import '../../models/category.dart';
import '../../features/subscriptions/presentation/screens/subscriptions_screen.dart';
import '../../features/subscriptions/presentation/screens/subscription_form_screen.dart';
import '../../features/subscriptions/presentation/screens/subscription_detail_screen.dart';
import '../../features/subscriptions/presentation/screens/subscription_settings_screen.dart';

class AppRouter {
  static final _rootNavigatorKey = GlobalKey<NavigatorState>();

  static CustomTransitionPage<void> _slidePage(
    GoRouterState state,
    Widget child,
  ) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(
                CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
              ),
          child: child,
        );
      },
    );
  }

  static final GoRouter router = GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    routes: [
      // Splash screen
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Shown once, before the first use
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),

      // Main navigation shell
      GoRoute(
        path: '/',
        name: 'home',
        builder: (context, state) => const MainNavigation(),
      ),

      // Transaction routes
      GoRoute(
        path: '/transaction/add',
        name: 'addTransaction',
        pageBuilder: (context, state) {
          final type = state.extra as TransactionType?;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditTransactionScreen(initialType: type),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
      GoRoute(
        path: '/transaction/edit',
        name: 'editTransaction',
        pageBuilder: (context, state) {
          final transaction = state.extra as Transaction;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditTransactionScreen(transaction: transaction),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Notes routes
      GoRoute(
        path: '/notes',
        name: 'notes',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const NotesScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
      GoRoute(
        path: '/notes/add',
        name: 'addNote',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const AddEditNoteScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
      GoRoute(
        path: '/notes/edit',
        name: 'editNote',
        pageBuilder: (context, state) {
          final note = state.extra as Note;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditNoteScreen(note: note),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Reminders routes
      GoRoute(
        path: '/reminders',
        name: 'reminders',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : null;
          final highlightNotificationId = extra?['highlightNotificationId'] as int?;
          return CustomTransitionPage(
            key: state.pageKey,
            child: RemindersScreen(highlightNotificationId: highlightNotificationId),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/reminders/add',
        name: 'addReminder',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const AddEditReminderScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(0, 1),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              );
            },
          );
        },
      ),
      GoRoute(
        path: '/reminders/edit',
        name: 'editReminder',
        pageBuilder: (context, state) {
          final reminder = state.extra as Reminder;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditReminderScreen(reminder: reminder),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              return SlideTransition(
                position:
                    Tween<Offset>(
                      begin: const Offset(1, 0),
                      end: Offset.zero,
                    ).animate(
                      CurvedAnimation(
                        parent: animation,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                child: child,
              );
            },
          );
        },
      ),

      // Subscription routes
      GoRoute(
        path: '/subscriptions',
        name: 'subscriptions',
        pageBuilder: (context, state) =>
            _slidePage(state, const SubscriptionsScreen()),
      ),
      GoRoute(
        path: '/subscriptions/form',
        name: 'subscriptionForm',
        pageBuilder: (context, state) => _slidePage(
          state,
          SubscriptionFormScreen(subscriptionId: state.extra as String?),
        ),
      ),
      GoRoute(
        path: '/subscriptions/detail',
        name: 'subscriptionDetail',
        pageBuilder: (context, state) => _slidePage(
          state,
          SubscriptionDetailScreen(subscriptionId: state.extra as String),
        ),
      ),
      GoRoute(
        path: '/subscriptions/settings',
        name: 'subscriptionSettings',
        pageBuilder: (context, state) =>
            _slidePage(state, const SubscriptionSettingsScreen()),
      ),

      // Budget setting route
      GoRoute(
        path: '/budget',
        name: 'budget',
        pageBuilder: (context, state) {
          final initialMonth = state.extra as DateTime?;
          return CustomTransitionPage(
            key: state.pageKey,
            child: BudgetSettingScreen(initialMonth: initialMonth),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Categories route
      GoRoute(
        path: '/categories',
        name: 'categories',
        pageBuilder: (context, state) {
          final isExpense = state.extra as bool? ?? true;
          return CustomTransitionPage(
            key: state.pageKey,
            child: CategoriesScreen(isExpense: isExpense),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
          );
        },
      ),
      // Subcategories route
      GoRoute(
        path: '/subcategories',
        name: 'subcategories',
        pageBuilder: (context, state) {
          final args = state.extra as Map<String, dynamic>;
          final category = args['category'] as Category;
          final categoryIndex = args['categoryIndex'] as int;
          return CustomTransitionPage(
            key: state.pageKey,
            child: SubcategoriesScreen(
              category: category,
              categoryIndex: categoryIndex,
            ),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
          );
        },
      ),

      // Bank message import route
      GoRoute(
        path: '/sms-import',
        name: 'smsImport',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const SmsImportScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0.05, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
          );
        },
      ),

      // Todos routes
      GoRoute(
        path: '/todos',
        name: 'todos',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const TodosScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
      GoRoute(
        path: '/todos/add',
        name: 'addTodo',
        pageBuilder: (context, state) {
          final scheduledDate = state.extra as DateTime?;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditTodoScreen(scheduledDate: scheduledDate),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
      GoRoute(
        path: '/todos/edit',
        name: 'editTodo',
        pageBuilder: (context, state) {
          final todo = state.extra as Todo;
          return CustomTransitionPage(
            key: state.pageKey,
            child: AddEditTodoScreen(todo: todo),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      GoRoute(
        path: '/home-widget',
        name: 'home-widget',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const HomeWidgetScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Settings routes
      GoRoute(
        path: '/configuration',
        name: 'configuration',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const ConfigurationScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Settings routes
      GoRoute(
        path: '/settings',
        name: 'settings',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const SettingsScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Security route
      GoRoute(
        path: '/security',
        name: 'security',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const SecurityScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Calculator route
      GoRoute(
        path: '/calculator',
        name: 'calculator',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const CalculatorScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(0, 1),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Sync route
      GoRoute(
        path: '/sync',
        name: 'sync',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const SyncScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Backup route
      GoRoute(
        path: '/backup',
        name: 'backup',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const BackupScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Feedback route
      GoRoute(
        path: '/feedback',
        name: 'feedback',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const FeedbackScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Help route
      GoRoute(
        path: '/help',
        name: 'help',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const HelpScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Privacy Policy route
      GoRoute(
        path: '/privacy-policy',
        name: 'privacyPolicy',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const PrivacyPolicyScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),

      // Terms of Service route
      GoRoute(
        path: '/terms-of-service',
        name: 'termsOfService',
        pageBuilder: (context, state) {
          return CustomTransitionPage(
            key: state.pageKey,
            child: const TermsOfServiceScreen(),
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
                  return SlideTransition(
                    position:
                        Tween<Offset>(
                          begin: const Offset(1, 0),
                          end: Offset.zero,
                        ).animate(
                          CurvedAnimation(
                            parent: animation,
                            curve: Curves.easeOutCubic,
                          ),
                        ),
                    child: child,
                  );
                },
          );
        },
      ),
    ],
  );
}

// Extension for easy navigation
extension GoRouterExtension on BuildContext {
  Future<T?> goToAddTransaction<T>({TransactionType? type}) async {
    final result = await GoRouter.of(
      this,
    ).pushNamed('addTransaction', extra: type);
    return result as T?;
  }

  Future<T?> goToEditTransaction<T>(Transaction transaction) async {
    final result = await GoRouter.of(
      this,
    ).pushNamed('editTransaction', extra: transaction);
    return result as T?;
  }

  void goToNotes() {
    GoRouter.of(this).pushNamed('notes');
  }

  Future<T?> goToAddNote<T>() async {
    final result = await GoRouter.of(this).pushNamed('addNote');
    return result as T?;
  }

  Future<T?> goToEditNote<T>(Note note) async {
    final result = await GoRouter.of(this).pushNamed('editNote', extra: note);
    return result as T?;
  }

  Future<T?> goToBudgetSetting<T>({DateTime? initialMonth}) async {
    final result = await GoRouter.of(this).pushNamed('budget', extra: initialMonth);
    return result as T?;
  }

  void goToCategories({bool isExpense = true}) {
    GoRouter.of(this).pushNamed('categories', extra: isExpense);
  }

  void goToSubcategories(Category category, int categoryIndex) {
    GoRouter.of(this).pushNamed(
      'subcategories',
      extra: {'category': category, 'categoryIndex': categoryIndex},
    );
  }

  void goToSmsImport() {
    GoRouter.of(this).pushNamed('smsImport');
  }

  Future<T?> goToAddTodo<T>({DateTime? scheduledDate}) async {
    final result = await GoRouter.of(
      this,
    ).pushNamed('addTodo', extra: scheduledDate);
    return result as T?;
  }

  Future<void> goToEditTodo(Todo todo) async {
    await GoRouter.of(this).pushNamed('editTodo', extra: todo);
  }

  void goToTodos() {
    GoRouter.of(this).pushNamed('todos');
  }

  void goToReminders() {
    GoRouter.of(this).pushNamed('reminders');
  }

  Future<T?> goToAddReminder<T>() async {
    final result = await GoRouter.of(this).pushNamed('addReminder');
    return result as T?;
  }

  Future<T?> goToEditReminder<T>(Reminder reminder) async {
    final result = await GoRouter.of(this).pushNamed('editReminder', extra: reminder);
    return result as T?;
  }

  void goToSubscriptions() {
    GoRouter.of(this).pushNamed('subscriptions');
  }

  void goToSubscriptionForm({String? id}) {
    GoRouter.of(this).pushNamed('subscriptionForm', extra: id);
  }

  Future<void> goToSubscriptionDetail(String id) async {
    await GoRouter.of(this).pushNamed('subscriptionDetail', extra: id);
  }

  void goToSubscriptionSettings() {
    GoRouter.of(this).pushNamed('subscriptionSettings');
  }

  void goToSettings() {
    GoRouter.of(this).pushNamed('settings');
  }

  void goToHomeWidget() {
    GoRouter.of(this).pushNamed('home-widget');
  }

  void goToConfiguration() {
    GoRouter.of(this).pushNamed('configuration');
  }

  void goToSecurity() {
    GoRouter.of(this).pushNamed('security');
  }

  void goToCalculator() {
    GoRouter.of(this).pushNamed('calculator');
  }

  void goToSync() {
    GoRouter.of(this).pushNamed('sync');
  }

  void goToBackup() {
    GoRouter.of(this).pushNamed('backup');
  }

  void goToFeedback() {
    GoRouter.of(this).pushNamed('feedback');
  }

  void goToHelp() {
    GoRouter.of(this).pushNamed('help');
  }

  void goToPrivacyPolicy() {
    GoRouter.of(this).pushNamed('privacyPolicy');
  }

  void goToTermsOfService() {
    GoRouter.of(this).pushNamed('termsOfService');
  }
}
