# 07 — User Flows

## 1. App Startup, Initialization & Onboarding Flow
```mermaid
flowchart TD
    Launch([Launch App]) --> Splash["Splash Screen"]
    Splash --> Init["Initialize Services"]
    Init --> InitOk{"Initialization successful?"}
    InitOk -->|No| ErrRetry["Error and Retry"] -->|Retry| Init
    InitOk -->|Yes| OnboardDone{"Onboarding completed?"}
    OnboardDone -->|No| Onboarding["Onboarding Slides (3 Swipeable Slides)"]
    Onboarding -->|Skip / Get Started| Welcome["Welcome Screen (/welcome)"]
    OnboardDone -->|Yes| ValidSession{"Valid session?"}
    ValidSession -->|No| Welcome
    ValidSession -->|Yes| ProfileDone{"Profile completed?"}
    ProfileDone -->|No| CompleteProfile["Complete Profile (/complete-profile)"] --> Home["Home Dashboard (/home)"]
    ProfileDone -->|Yes| Home
```

## 2. Doctor Discovery to Appointment Booking Flow
```mermaid
flowchart LR
    Home["Home / Specialty Chip"] --> Discovery["Doctor Discovery (/doctors)"]
    Discovery -->|Search / Filter| FilteredList["Filtered Doctor Cards"]
    FilteredList -->|Tap Doctor| Detail["Doctor Detail (/doctors/:id)"]
    Detail -->|Tap Book Appointment| Book["Book Appointment (/doctors/:id/book)"]
    Book -->|Select Type + Slot + Reason + Payment| Confirm["Confirm & Pay"]
    Confirm --> Appointments["Bookings (/appointments)"]
```

## 3. Appointment Management & Consultation Flow
```mermaid
flowchart TD
    Appts["Bookings (/appointments)"] --> Upcoming["Upcoming Tab"]
    Upcoming -->|Tap Check-In QR| QrPass["Clinic Check-In QR Sheet"]
    Upcoming -->|Tap Reschedule| SlotModal["Select New Open Slot"] --> UpdateAppt["Update Appointment"]
    Upcoming -->|Tap Cancel| ConfirmCancel{"Confirm Dialog"}
    ConfirmCancel -->|Yes| Cancelled["Mark Cancelled"]
    Upcoming -->|Tap Join Call| Consult["Consultation Room (/consultation/:id)"]
    Consult -->|Toggle Mic/Cam/Speaker| UpdateUI["Update Call Controls"]
    Consult -->|Send Chat Message| AppendMsg["Patient Msg -> Simulated Doctor Reply"]
    Consult -->|End Call| Appts
```

## 4. Medical Records, Medications & Prescriptions Flow
```mermaid
flowchart LR
    Records["Medical Records (/records)"] -->|Tap Category / Search| FilteredRec["Filtered Records + Vitals Chart"]
    FilteredRec -->|Tap Card| RecDetail["Record Detail (/records/:id)"]
    Records -->|Tap + Add Record| AddSheet["Add Record Bottom Sheet"]
    AddSheet -->|Submit Valid Form| SaveRec["Prepend New Record"]
    HomeOrRecords["Home / Records"] -->|Tap Prescriptions| Rx["Prescriptions (/prescriptions)"]
    Rx -->|Tap Request Refill| Refill["Update Status -> Refill Requested"]
    HomeOrProfile["Home / Profile"] -->|Tap Medications| Meds["Medications & Reminders (/medications)"]
```
