# \# FocusFlow – Smart Study Planner 🎯

# 

# A student productivity and study management application for \*\*Android and Web\*\*, built with \*\*Flutter + Firebase\*\*.

# 

# FocusFlow brings students' subjects, tasks, exams, study schedules, notes, focus timer, collaboration and productivity tracking together in one place.

# 

# \---

# 

# \## 1. What is FocusFlow?

# 

# | | |

# |---|---|

# | \*\*Type\*\* | Student productivity \& study management app |

# | \*\*Users\*\* | Individual students and collaborative study groups |

# | \*\*Platforms\*\* | Android, Web (Windows planned later) |

# | \*\*Goal\*\* | Help students organize academic activities, manage deadlines, track productivity and build consistent study habits |

# 

# \---

# 

# \## 2. Tech Stack

# 

# | Category | Technology |

# |---|---|

# | Framework / Language | Flutter, Dart (Android Studio) |

# | UI | Material Design 3, Blue \& White theme |

# | State Management | Provider |

# | Navigation | GoRouter |

# | Authentication | Firebase Authentication (Email/Password, Google) |

# | Database | Cloud Firestore |

# | File Storage | Firebase Storage |

# | Notifications | Flutter Local Notifications, Firebase Cloud Messaging |

# | Charts | FL Chart |

# | AI | Firebase AI Logic with Gemini Developer API |

# | Local Preferences | Shared Preferences |

# 

# \---

# 

# \## 3. Features

# 

# 1\. \*\*Authentication \& Profile\*\* – Email verification, strong-password checklist, login, Google sign-in, forgot/change password, profile management and account deletion.

# 

# 2\. \*\*Dashboard\*\* – Today's date, daily goal and progress, today's schedule, upcoming exams, pending tasks, study streak and quick actions.

# 

# 3\. \*\*Subject Management\*\* – Add, edit and delete subjects with course code, credit, color, teacher and weekly target hours.

# 

# 4\. \*\*Tasks \& Assignments\*\* – Manage academic tasks with deadlines, priorities, estimated time and completion status.

# 

# 5\. \*\*Smart Study Planner\*\* – Rule-based daily/weekly schedule generator using deadlines, priority, available hours and preparation progress. Detects conflicts and reschedules unfinished sessions without silently overwriting manual schedules.

# 

# 6\. \*\*Exam Management\*\* – Exam date, time, location, important topics, countdown and preparation checklist.

# 

# 7\. \*\*Pomodoro / Focus Timer\*\* – Focus session, short break, long break, custom durations, session history and subject selection.

# 

# 8\. \*\*Notes\*\* – Create, edit, delete, search and organize notes by subject, with favorites.

# 

# 9\. \*\*Reminders \& Notifications\*\* – Deadline, exam, study-session and daily-goal reminders, custom reminders and notification preferences.

# 

# 10\. \*\*Progress Analytics\*\* – Daily, weekly and monthly study hours, subject-wise time, task and Pomodoro statistics, goal achievement and charts.

# 

# 11\. \*\*Gamification\*\* – Study streaks, points, weekly goals, badges and milestones.

# 

# 12\. \*\*AI Study Assistant\*\* – Four modes: study suggestions, revision strategies, topic explanations and practice questions, using the student's real subjects, exams and tasks as context.

# 

# 13\. \*\*Study Circle \& Collaboration\*\* – Create study groups, manage membership with owner approval, communicate through group messaging, share study notes and receive push notifications for new messages.

# 

# 14\. \*\*Settings\*\* – Profile, password, light/dark mode, notification preferences, daily goal, preferred study hours, Pomodoro durations, logout and account deletion.

# 

# \### Planned Additions

# 

# \- \*\*CGPA Prediction\*\* – Following the NDUB grading system for theory and lab courses.

# \- \*\*Exam-Routine-Based Preparation Recommender\*\* – Suggests which subject to study each day and for how long based on preparation level.

# 

# \---

# 

# \## 4. Architecture

# 

# ```text

# Flutter UI

# &#x20;   ↓

# Provider (State Management)

# &#x20;   ↓

# Repositories / Business Logic

# &#x20;   ↓

# Firebase Services

# &#x20;   ↓

# Secure Backend (AI \& Notifications)

# ```

# 

# \### Project Structure

# 

# ```text

# lib/

# ├── main.dart

# ├── app.dart

# ├── core/

# ├── models/

# ├── services/

# ├── repositories/

# ├── providers/

# ├── features/

# │   ├── authentication/

# │   ├── dashboard/

# │   ├── subjects/

# │   ├── tasks/

# │   ├── planner/

# │   ├── exams/

# │   ├── pomodoro/

# │   ├── notes/

# │   ├── reminders/

# │   ├── analytics/

# │   ├── gamification/

# │   ├── study\_circle/

# │   ├── ai\_assistant/

# │   └── settings/

# └── navigation/

# ```

# 

# \---

# 

# \## 5. Database – Cloud Firestore

# 

# User-specific data is organized under:

# 

# ```text

# users/{userId}/

# ```

# 

# Main collections include:

# 

# `subjects`, `tasks`, `exams`, `schedules`, `studySessions`, `notes`, `reminders`, `goals`, `achievements`, `aiHistory`

# 

# Study Circle collaboration uses additional group and messaging data.

# 

# \### Key Principles

# 

# \- Firebase Authentication UID identifies each user.

# \- Users can access only their authorized data.

# \- Firestore Security Rules validate fields and protect server-controlled data.

# \- Dates and times are stored as Firestore Timestamps.

# \- `studySessions` is the single source of truth for real study time.

# 

# \---

# 

# \## 6. Design

# 

# \- \*\*Theme:\*\* Calm Blue \& White.

# \- \*\*Primary Blue:\*\* `#355C7D`

# \- \*\*Pastel Background:\*\* `#B7E9F6`

# \- \*\*Secondary Blue:\*\* `#6C9BCF`

# \- \*\*Accent:\*\* `#A8DADC`

# \- \*\*Text:\*\* `#263746`

# 

# Rounded cards, responsive layouts, animated backgrounds, hover effects and modern Material Design 3 components.

# 

# \---

# 

# \## 7. Development Status

# 

# The application is developed module by module, with testing before moving to the next stage.

# 

# | Module | Status |

# |---|---|

# | Project Setup, Theme \& Navigation | Done |

# | Firebase Setup (Auth, Firestore) | Done |

# | Authentication \& Profile | Done |

# | Dashboard | Done |

# | Subject Management | Done |

# | Task Management | Done |

# | Exam Management | Done |

# | Pomodoro, Planner, Notes, Analytics, Gamification, Reminders | Done |

# | Study Circle \& Collaboration | In Progress |

# | AI Study Assistant | In Progress |

# | CGPA Prediction | Planned |

# | Exam Preparation Recommender | Planned |

# | Final Testing \& Optimization | Pending |

# 

# \---

# 

# \## 8. Getting Started

# 

# \### Prerequisites

# 

# \- Flutter SDK

# \- Dart SDK

# \- Android Studio

# \- Firebase Project

# 

# \### Installation

# 

# 1\. Clone the repository:

# 

# ```bash

# git clone YOUR\_GITHUB\_REPOSITORY\_URL

# ```

# 

# 2\. Navigate to the project:

# 

# ```bash

# cd focusflow

# ```

# 

# 3\. Install dependencies:

# 

# ```bash

# flutter pub get

# ```

# 

# 4\. Configure Firebase for your environment.

# 

# 5\. Run the application:

# 

# ```bash

# flutter run

# ```

# 

# \---

# 

# \## 9. Firebase Configuration \& Security

# 

# FocusFlow uses Firebase Authentication, Cloud Firestore, Firebase Storage, Firebase Cloud Messaging and Firebase AI services.

# 

# Configure your own Firebase project and required platform-specific credentials before running the application.

# 

# \*\*Important:\*\* Never commit private keys, service account credentials or secret environment variables to GitHub.

# 

# \---

# 

# \## 10. Quality Principles

# 

# \- No fake data, hardcoded dynamic values or placeholder actions in finished features.

# \- Proper loading, error and empty states.

# \- Reusable widgets and separated models, providers, repositories and services.

# \- New modules must not break existing features.

# \- AI credentials must never be exposed inside the application.

# 

# \---

# 

# \*\*FocusFlow | Plan Better. Focus Deeper. Learn Smarter.\*\*

