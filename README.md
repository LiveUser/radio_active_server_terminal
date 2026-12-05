# radio_active_server

Ham radio contest server.

## Credits (100% hecho en Puerto Rico)

Code: Radamés Jomuel Valentín Reyes

Software idea: KP4Net Lares

## API Reference

All requests must be of type POST.

All requests should point to:

```text
/graphene
```

The POST request body must be in BSON format.

---

## Queries

### Valid Credentials

Verifies if the administrator password is valid.

#### Request

```dart
{
  "variables": {
    "password": "password"
  },
  "query": "validCredentials"
}
```

#### Response

```dart
true
```

or

```dart
false
```

---

### Get Contests

Returns all available contests.

#### Request

```dart
{
  "variables": {},
  "query": "getContests"
}
```

#### Response

```dart
[
  {
    "uuid": "contest_uuid",
    "contestName": "Field Day 2026",
    "from": "2026-06-28 00:00:00.000Z",
    "to": "2026-06-29 23:59:59.000Z",
    "toleranceInMinutes": 15,
    "rules": "Contest rules",
    "description": "Contest description"
  }
]
```

---

### Get User Entries

Returns all entries belonging to a callsign within a contest.

#### Request

```dart
{
  "variables": {
    "contestUUID": "contest_uuid",
    "callSign": "KP4XYZ"
  },
  "query": "getUserEntries"
}
```

#### Response

```dart
[
  {
    "uuid": "entry_uuid",
    "callSign": "WP4ABC",
    "dateTime": "2026-06-28T14:32:00Z",
    "band": "20m",
    "mode": "SSB",
    "frequency": 14.250
  }
]
```

---

### Fetch Records

Returns complete contest information including all contestants and entries.

#### Request

```dart
{
  "variables": {
    "contestUUID": "contest_uuid"
  },
  "query": "fetchRecords"
}
```

#### Response

```dart
{
  "uuid": "contest_uuid",
  "contestName": "Field Day 2026",
  "contestants": [
    {
      "callSign": "KP4XYZ",
      "entries": [
        {
          "callSign": "WP4ABC",
          "dateTime": "2026-06-28T14:32:00Z",
          "band": "20m",
          "mode": "SSB",
          "frequency": 14.250
        }
      ]
    }
  ]
}
```

---

## Mutations

### Update Admin Password

Updates the administrator password.

#### Request

```dart
{
  "variables": {
    "currentPassword": "oldPassword",
    "newPassword": "newPassword"
  },
  "mutation": "updateAdminPassword"
}
```

#### Response

```dart
"Password updated successfully"
```

---

### Add Contest

Creates a new contest.

#### Request

```dart
{
  "variables": {
    "password": "adminPassword",
    "contestName": "Field Day 2026",
    "from": "2026-06-28T00:00:00Z",
    "to": "2026-06-29T23:59:59Z",
    "toleranceInMinutes": 15,
    "rules": "Contest rules",
    "description": "Contest description"
  },
  "mutation": "addContest"
}
```

#### Response

```dart
"Contest added successfully"
```

---

### Update Contest

Updates an existing contest.

#### Request

```dart
{
  "variables": {
    "password": "adminPassword",
    "uuid": "contest_uuid",
    "contestName": "Updated Contest",
    "from": "2026-06-28T00:00:00Z",
    "to": "2026-06-29T23:59:59Z",
    "toleranceInMinutes": 15,
    "rules": "Updated rules",
    "description": "Updated description"
  },
  "mutation": "updateContest"
}
```

#### Response

```dart
"Contest updated successfully"
```

---

### Delete Contest

Deletes an existing contest.

#### Request

```dart
{
  "variables": {
    "password": "adminPassword",
    "uuid": "contest_uuid"
  },
  "mutation": "deleteContest"
}
```

#### Response

```dart
"Contest deleted successfully"
```

---

### Import Files

Imports ADIF or Cabrillo log files into a contest.

The file contents should be provided as a string.

#### Request

```dart
{
  "variables": {
    "contestUUID": "contest_uuid",
    "callSign": "KP4XYZ",
    "fileString": "<EOH>\n..."
  },
  "mutation": "importFiles"
}
```

#### Response

```dart
"Entries added"
```

#### Supported Formats

- ADIF
- Cabrillo

---

### Create Entry

Creates a single contest log entry.

#### Request

```dart
{
  "variables": {
    "contestUUID": "contest_uuid",
    "callSign": "KP4XYZ",
    "newEntry": {
      "callSign": "WP4ABC",
      "dateTime": "2026-06-28T14:32:00Z",
      "band": "20m",
      "mode": "SSB",
      "frequency": 14.250
    }
  },
  "mutation": "createEntry"
}
```

#### Response

```dart
"Entry added"
```

---

### Modify Entry

Updates an existing log entry.

#### Request

```dart
{
  "variables": {
    "entryUUID": "entry_uuid",
    "contestUUID": "contest_uuid",
    "updatedEntry": {
      "callSign": "WP4ABC",
      "dateTime": "2026-06-28T14:35:00Z",
      "band": "20m",
      "mode": "CW",
      "frequency": 14.050
    }
  },
  "mutation": "modifyEntry"
}
```

#### Response

```dart
"Entry updated successfully"
```

---

## Contest Entry Format

Contest entries use the following structure:

```dart
{
  "callSign": String,
  "dateTime": String,
  "band": String,
  "mode": String,
  "frequency": num
}
```

---

## Error Responses

Errors are returned when an operation fails.

Examples:

```dart
"Invalid credentials"
```

```dart
"Duplicate entry"
```

```dart
"Outside contest submission window"
```