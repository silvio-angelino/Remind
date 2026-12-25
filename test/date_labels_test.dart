import 'package:flutter_test/flutter_test.dart';
import 'package:remind/models/assignment.dart';
import 'package:remind/utils/date_labels.dart';
import 'package:remind/widgets/role_subtitle.dart';

void main() {
  group('greetingFor', () {
    test('mattina, pomeriggio e sera', () {
      expect(greetingFor(DateTime(2026, 11, 20, 8)), 'Buongiorno');
      expect(greetingFor(DateTime(2026, 11, 20, 12, 59)), 'Buongiorno');
      expect(greetingFor(DateTime(2026, 11, 20, 15)), 'Buon pomeriggio');
      expect(greetingFor(DateTime(2026, 11, 20, 21)), 'Buonasera');
      expect(greetingFor(DateTime(2026, 11, 20, 2)), 'Buonasera');
    });
  });

  test('firstNameOf', () {
    expect(firstNameOf('  Mario   Rossi '), 'Mario');
    expect(firstNameOf(''), '');
  });

  group('relativeDayLabel', () {
    final now = DateTime(2026, 11, 20, 18, 30);

    test('giorni vicini', () {
      expect(relativeDayLabel(DateTime(2026, 11, 20), now), 'Oggi');
      expect(relativeDayLabel(DateTime(2026, 11, 21), now), 'Domani');
      expect(relativeDayLabel(DateTime(2026, 11, 23), now), 'Tra 3 giorni');
      expect(relativeDayLabel(DateTime(2026, 11, 19), now), 'Ieri');
    });

    test('settimane e mesi', () {
      expect(relativeDayLabel(DateTime(2026, 12, 6), now), 'Tra 2 settimane');
      expect(relativeDayLabel(DateTime(2027, 2, 20), now), 'Tra 3 mesi');
    });

    test('attraversa il cambio dell’ora legale senza errori', () {
      final beforeDst = DateTime(2027, 3, 27, 23);
      expect(daysUntil(DateTime(2027, 3, 28), beforeDst), 1);
      expect(daysUntil(DateTime(2027, 3, 29), beforeDst), 2);
    });
  });

  test('monthHeaderLabel', () {
    expect(monthHeaderLabel(DateTime(2026, 11, 3)), 'Novembre 2026');
  });

  group('matchesSearch', () {
    test('ignora maiuscole, accenti e ordine delle parole', () {
      expect(matchesSearch('lettura bibbia', ['Lettura della Bibbia']), isTrue);
      expect(matchesSearch('MARTEDI', ['Martedì 24 novembre']), isTrue);
      expect(matchesSearch('sala rossi', ['Pulizia', 'Sala', 'Mario Rossi']),
          isTrue);
    });

    test('richiede tutte le parole', () {
      expect(matchesSearch('lettura microfoni', ['Lettura della Bibbia']),
          isFalse);
    });

    test('query vuota e campi nulli', () {
      expect(matchesSearch('   ', [null]), isTrue);
      expect(matchesSearch('x', [null, null]), isFalse);
    });
  });

  group('parti del programma', () {
    test('nome e numero senza ripetizioni', () {
      final part = Assignment(
        id: 'p',
        type: 'Fare discepoli',
        title: '4. Fare discepoli',
        date: DateTime(2026, 11, 26),
        time: '19:20',
        durationMinutes: 5,
        assistantName: 'Giulia Neri',
      );
      expect(part.displayTitle, '4. Fare discepoli');
      expect(part.displaySubtitle, 'Conduci tu · Assistente: Giulia Neri');
      expect(part.programPart, 'Parte 4 · Efficaci nel ministero');
      expect(part.partnerRole, 'Conduci tu');
      expect(part.roleSummary, 'Conduci tu · Assistente: Giulia Neri');

      // Anche quando il numero arriva nel tipo.
      final numbered = Assignment(
        id: 'q',
        type: '4. Fare discepoli',
        title: '4. Fare discepoli',
        date: DateTime(2026, 11, 26),
        time: '19:20',
        durationMinutes: 5,
      );
      expect(numbered.displayTitle, '4. Fare discepoli');
      expect(numbered.displaySubtitle, 'Adunanza infrasettimanale');
      expect(numbered.programPart, 'Parte 4 · Efficaci nel ministero');

      // Un discorso: il titolo "5. Discorso" non si ripete.
      final talk = Assignment(
        id: 'r',
        type: 'Discorso',
        title: '5. Discorso',
        date: DateTime(2026, 11, 26),
        time: '19:30',
        durationMinutes: 5,
      );
      expect(talk.displayTitle, '5. Discorso');
      expect(talk.displaySubtitle, 'Adunanza infrasettimanale');
      expect(talk.programPart, 'Parte 5 · Efficaci nel ministero');
    });

    test('la durata solo a chi tiene una parte', () {
      Assignment make(String type, {int minutes = 4, bool assistant = false}) =>
          Assignment(
            id: type,
            type: type,
            date: DateTime(2026, 11, 26),
            time: '19:00',
            durationMinutes: minutes,
            role: assistant ? AssignmentRole.assistant : AssignmentRole.primary,
          );

      expect(make('Lettura biblica').showsDuration, isFalse);
      expect(make('Lettore studio biblico', minutes: 30).showsDuration, isFalse);
      expect(make('Studio biblico di congregazione', minutes: 30).showsDuration,
          isTrue);
      expect(make('Fare discepoli', minutes: 5, assistant: true).showsDuration,
          isFalse);
      expect(make('Microfoni', minutes: 0).showsDuration, isFalse);
    });

    test('le pulizie indicano il luogo', () {
      final cleaning = Assignment(
        id: 'c',
        type: 'Pulizia Sala del Regno',
        title: 'Gruppo 2',
        date: DateTime(2026, 11, 23),
        endDate: DateTime(2026, 11, 29),
        time: '',
        durationMinutes: 0,
      );
      expect(cleaning.displayTitle, 'Pulizie Sala del Regno');
      expect(cleaning.displaySubtitle, 'Gruppo 2');
            expect(
        cleaning.weekRangeLabel.replaceAll('\u00A0', ' '),
        'Settimana dal 23 al 29 novembre',
      );

      // Davanti a 8 e 11 l'articolo si elide.
      String range(DateTime from, DateTime to) => Assignment(
            id: 'p',
            type: 'Pulizie Sala del Regno',
            date: from,
            endDate: to,
            time: '',
            durationMinutes: 0,
          ).weekRangeLabel.replaceAll('\u00A0', ' ');
      expect(
        range(DateTime(2027, 3, 8), DateTime(2027, 3, 14)),
        'Settimana dall’8 al 14 marzo',
      );
      expect(
        range(DateTime(2027, 1, 5), DateTime(2027, 1, 11)),
        'Settimana dal 5 all’11 gennaio',
      );
      expect(
        range(DateTime(2027, 2, 22), DateTime(2027, 2, 28)),
        'Settimana dal 22 al 28 febbraio',
      );
      expect(fromDayLabel(1), 'dal 1°');
      expect(toDayLabel(27), 'al 27');
      expect(fromDayLabel(11), 'dall’11');
      expect(cleaning.meaningfulLocation, 'Sala del Regno');
    });
  });

  test('incarichi alle adunanze: infrasettimanale o del fine settimana', () {
    Assignment duty(DateTime date) => Assignment(
          id: 'm',
          type: 'Microfoni',
          date: date,
          time: '19:00',
          durationMinutes: 0,
        );

    expect(duty(DateTime(2026, 11, 26)).meetingLabel,
        'Adunanza infrasettimanale');
    expect(duty(DateTime(2026, 11, 29)).meetingLabel,
        'Adunanza del fine settimana');
  });

  test('incarico in sala: niente luogo scontato e niente durata', () {
    final assignment = Assignment(
      id: '1',
      type: 'Microfoni',
      date: DateTime(2026, 11, 24),
      time: '19:00',
      durationMinutes: 0,
      location: 'Sala del Regno',
    );

    // La Sala del Regno è il luogo di sempre: non viene ripetuta.
    expect(assignment.meaningfulLocation, isNull);
    expect(assignment.meetingLabel, 'Adunanza infrasettimanale');
    expect(assignment.showsDuration, isFalse);
  });

  test('il luogo delle adunanze per il servizio di campo si vede sempre', () {
    final assignment = Assignment(
      id: '3',
      type: 'Adunanza per il servizio di campo',
      title: 'Conduzione adunanza per il servizio di campo',
      date: DateTime(2026, 11, 28),
      time: '09:30',
      durationMinutes: 0,
      location: 'Sala del Regno',
    );

    expect(assignment.meaningfulLocation, 'Sala del Regno');
    expect(assignment.displaySubtitle, 'Conduci tu');
    expect(assignment.displayTitle, 'Conduzione adunanza per il servizio di campo');
  });

  test('il luogo compare quando non è la Sala del Regno', () {
    final assignment = Assignment(
      id: '2',
      type: 'Testimonianza pubblica',
      date: DateTime(2026, 11, 23),
      time: '10:00',
      durationMinutes: 120,
      location: 'Piazza del Comune',
    );

    expect(assignment.meaningfulLocation, 'Piazza del Comune');
  });

  group('ogni incarico mostra le sue informazioni', () {
    Assignment make(
      String type, {
      String? title,
      DateTime? date,
      DateTime? endDate,
      String time = '',
      int minutes = 0,
      String? location,
      String? assistant,
      String? primary,
      bool asAssistant = false,
    }) =>
        Assignment(
          id: type,
          type: type,
          title: title,
          date: date ?? DateTime(2026, 12, 2),
          endDate: endDate,
          time: time,
          durationMinutes: minutes,
          location: location,
          assistantName: assistant,
          primaryName: primary,
          role: asAssistant ? AssignmentRole.assistant : AssignmentRole.primary,
        );

    test('presidente: orario e lettura della settimana', () {
      final midweek = make('Presidente',
          time: '19:15',
          title: 'Lettura biblica settimanale: Geremia 49-50');
      expect(midweek.kind, AssignmentKind.chairman);
      expect(midweek.displayTitle, 'Presidente');
      expect(midweek.displaySubtitle, 'Adunanza infrasettimanale');
      expect(midweek.weeklyReading, isNull);
      expect(midweek.theme, isNull);

      final weekend = make('Presidente',
          date: DateTime(2026, 11, 29),
          title: '«Di quali promesse vi fidate?» — Andrea Neri');
      expect(weekend.displaySubtitle, 'Adunanza del fine settimana');
      expect(weekend.theme, 'Di quali promesse vi fidate?');
      expect(weekend.speaker, 'Andrea Neri');
      expect(weekend.weeklyReading, isNull);
    });

    test('tesori e vita cristiana: il tema, mai "Parte n.7"', () {
      final old = make('Vita cristiana',
          title: 'Parte n.7 - Adunanza infrasettimanale',
          time: '20:06',
          minutes: 15);
      expect(old.displayTitle, '7. Vita cristiana');
      expect(old.displaySubtitle, 'Adunanza infrasettimanale');
      expect(old.theme, isNull);
      expect(old.programPart, 'Parte 7 · Vita cristiana');
      expect(old.showsDuration, isTrue);

      final themed = make('Vita cristiana',
          title: '7. Non dimentichiamo mai quello che Geova ricorda');
      expect(themed.theme, 'Non dimentichiamo mai quello che Geova ricorda');
      expect(themed.displayTitle, '7. Non dimentichiamo mai quello che Geova ricorda');
      expect(themed.displaySubtitle, 'Vita cristiana');
      // Il tema è nel titolo.
      // Il tema è già sotto il titolo: niente riga in più.
      expect(themed.talkTheme, isNull);

      final treasures = make('Tesori della Parola di Dio',
          title: '1. Aiutiamo altri [...] dalla misericordia di Geova');
      expect(treasures.displayTitle, '1. Tesori della Parola di Dio');
      expect(treasures.displaySubtitle,
          'Aiutiamo altri [...] dalla misericordia di Geova');
      expect(treasures.theme, 'Aiutiamo altri [...] dalla misericordia di Geova');
      final localNeeds = make('Bisogni locali', title: '7. Bisogni locali');
      expect(localNeeds.theme, isNull);
      expect(localNeeds.displayTitle, '7. Bisogni locali');
      expect(localNeeds.displaySubtitle, 'Vita cristiana');

      final gems = make('Gemme spirituali',
          title: '2. Gemme spirituali · Lettura biblica settimanale: Geremia 49-50',
          minutes: 10,
          time: '19:31');
      expect(gems.weeklyReading, 'Geremia 49–50');
      expect(gems.showsDuration, isTrue);
    });

    test('studio biblico: chi conduce e chi legge', () {
      final conductor = make('Studio biblico di congregazione',
          title: '8. Studio biblico di congregazione',
          minutes: 30,
          assistant: 'Luca Bianchi');
      expect(conductor.roleSummary, 'Conduci tu · Lettore: Luca Bianchi');
      expect(conductor.showsDuration, isTrue);

      final reader = make('Studio biblico di congregazione',
          minutes: 30, primary: 'Paolo Verdi', asAssistant: true);
      expect(reader.roleSummary, 'Sei il lettore · Conduttore: Paolo Verdi');
      expect(reader.showsDuration, isFalse);

      // Dati di prima: due righe separate.
      final oldReader =
          make('Lettore studio biblico di congregazione', minutes: 30);
      expect(oldReader.displayTitle, 'Studio biblico di congregazione');
      expect(oldReader.partnerRole, 'Sei il lettore');
      expect(oldReader.roleContextText, isNull);
    });

    test('servizi della settimana: la postazione', () {
      final week = DateTime(2026, 11, 30);
      final end = DateTime(2026, 12, 6);
      final mic = make('Microfonista',
          title: 'Mic. 2 Tab Informazioni', date: week, endDate: end);
      expect(mic.displayTitle, 'Microfonista');
      expect(mic.displaySubtitle, 'Mic. 2 (Tab. Informazioni)');
      expect(
        mic.weekLabel.replaceAll('\u00A0', ' '),
        'Settimana del 30 novembre',
      );
      expect(mic.isWeeklyDuty, isTrue);
      expect(mic.meetingLabel, isNull);

      final av = make('Audio/Video', title: 'MIXER', date: week, endDate: end);
      expect(av.displayTitle, 'Audio/Video');
      expect(av.displaySubtitle, 'Sei al Mixer');
      expect(make('Audio/Video', title: 'PC', date: week, endDate: end)
          .displaySubtitle, 'Sei al PC');

      final usher =
          make('Usciere', title: 'Parcheggio', date: week, endDate: end);
      expect(usher.displayTitle, 'Usciere · Parcheggio');
      expect(
        usher.displaySubtitle?.replaceAll('\u00A0', ' '),
        'Settimana del 30 novembre',
      );
    });

    test('testimonianza pubblica: con chi', () {
      final shift = make('Testimonianza pubblica',
          time: '10:00',
          minutes: 120,
          location: 'Mercato',
          title: 'Con Anna Russo ed Elena Galli');
      expect(shift.companions, 'Anna Russo ed Elena Galli');
      expect(shift.displaySubtitle, 'Mercato');
      expect(shift.showsDuration, isFalse);
      expect(shift.timeRange, '10:00\u00A0–\u2060\u00A012:00');
      // Il luogo è già sotto il titolo: vicino all'ora non si ripete.
      expect(shift.placeBesideTime, isNull);
      final zoom = make('Adunanza per il servizio di campo',
          time: '16:00', location: 'Zoom');
      expect(zoom.placeBesideTime, 'Su Zoom');
    });

    test('persona fuori elenco: ognuno vede il proprio ruolo', () {
      final helper = make('Coltivare l’interesse',
          title: '5. Coltivare l’interesse · Studente: Carla Rossi',
          time: '19:50',
          minutes: 4);
      expect(helper.displayTitle, '5. Coltivare l’interesse');
      expect(helper.displaySubtitle, 'Sei l’assistente · Conduce: Carla Rossi');
      expect(helper.actsAsHelper, isTrue);
      expect(helper.roleSummary, 'Sei l’assistente · Conduce: Carla Rossi');
      expect(helper.showsDuration, isFalse);
      expect(helper.programPart, 'Parte 5 · Efficaci nel ministero');

      final student = make('Coltivare l’interesse',
          title: '5. Coltivare l’interesse · Assistente: Rosa Bianchi',
          time: '19:50',
          minutes: 4);
      expect(student.roleSummary, 'Conduci tu · Assistente: Rosa Bianchi');
      expect(student.showsDuration, isTrue);

      final reader = make('Studio biblico di congregazione',
          title: '8. Studio biblico di congregazione · Conduttore: Paolo Verdi',
          minutes: 30);
      expect(reader.roleSummary, 'Sei il lettore · Conduttore: Paolo Verdi');
      expect(reader.showsDuration, isFalse);

      final talk = make('Efficaci nel ministero',
          title: '6. Cosa direste? · Assistente: Rosa Bianchi');
      expect(talk.displayTitle, '6. Cosa direste?');
      expect(talk.displaySubtitle, 'Conduci tu · Assistente: Rosa Bianchi');
    });

    test('studio biblico: parte n. 8, il lettore e non l’assistente', () {
      final conductor = make('Studio biblico di congregazione',
          title: '8. Studio biblico di congregazione',
          time: '20:21',
          minutes: 30,
          assistant: 'Luca Bianchi');
      expect(conductor.displayTitle, '8. Studio biblico di congregazione');
      expect(conductor.displaySubtitle, 'Conduci tu · Lettore: Luca Bianchi');
      expect(conductor.partnerRole, 'Conduci tu');
      expect(conductor.roleContextText, 'Lettore: Luca Bianchi');
      expect(conductor.roleSummary.contains('ssistente'), isFalse);
    });

    test('fine settimana: il tema a chi serve', () {
      final talk = make('Discorso pubblico',
          date: DateTime(2026, 11, 22),
          title: 'Continuate a perdonarvi gli uni gli altri senza riserve');
      expect(talk.displayTitle, 'Discorso pubblico');
      expect(talk.displaySubtitle,
          'Continuate a perdonarvi gli uni gli altri senza riserve');

      final chairman = make('Presidente',
          date: DateTime(2026, 11, 29),
          title: '«Di quali promesse vi fidate?» — Andrea Neri');
      expect(chairman.talkTheme, 'Di quali promesse vi fidate?');
      expect(chairman.speaker, 'Andrea Neri');

      // Al lettore della Torre di Guardia il discorso non serve.
      final reader = make('Lettore Torre di Guardia',
          date: DateTime(2026, 11, 29),
          title: '«Di quali promesse vi fidate?» — Andrea Neri');
      expect(reader.talkTheme, isNull);
      expect(reader.speaker, isNull);
      expect(reader.displaySubtitle, 'Adunanza del fine settimana');
    });

    test('servizio di campo su Zoom: chi conduce e chi avvia', () {
      final conductor = make('Adunanza per il servizio di campo',
          title: 'Conduzione adunanza per il servizio di campo',
          time: '16:00',
          location: 'Zoom',
          assistant: 'Davide Rossi');
      expect(conductor.displaySubtitle, 'Conduci tu · Avvia: Davide Rossi');
      expect(conductor.fieldServicePartner?.label, 'Avvia Zoom');
      expect(conductor.fieldServicePartner?.name, 'Davide Rossi');

      final starter = make('Adunanza per il servizio di campo',
          title: 'Conduzione adunanza per il servizio di campo',
          time: '16:00',
          location: 'Zoom',
          primary: 'Paolo Verdi',
          asAssistant: true);
      expect(starter.displaySubtitle, 'Avvii tu · Conduttore: Paolo Verdi');
      expect(starter.roleLead, 'Avvii tu');
      expect(starter.fieldServicePartner?.label, 'Conduce');
      expect(starter.isOnline, isTrue);
    });

    test('un tema che nomina altro non cambia il tipo', () {
      final part = make('Vita cristiana',
          title: '7. Prepariamoci per il servizio di campo');
      expect(part.kind, AssignmentKind.christianLife);
      expect(part.meaningfulLocation, isNull);
    });
  });

  test('titoli su due righe senza parole orfane', () {
    expect(balancedTitle('Tesori della Parola di Dio'),
        'Tesori della Parola di\u00A0Dio');
    expect(balancedTitle('Lettore Torre di Guardia'),
        'Lettore Torre di\u00A0Guardia');
    expect(balancedTitle('Gemme spirituali'), 'Gemme spirituali');
    expect(balancedTitle('Adunanza per il servizio di campo'),
        'Adunanza per il servizio di\u00A0campo');
  });

  test('periodi di indisponibilità nel Profilo', () {
    final now = DateTime(2026, 12, 16, 10);
    String label(DateTime a, DateTime b) => unavailabilityLabel(a, b, now);
    expect(label(DateTime(2026, 12, 16), DateTime(2026, 12, 16)), 'oggi');
    expect(
      label(DateTime(2026, 12, 14), DateTime(2026, 12, 31)),
      'fino al 31 dicembre',
    );
    expect(
      label(DateTime(2026, 12, 10), DateTime(2027, 1, 8)),
      'fino all’8 gennaio',
    );
    expect(
      label(DateTime(2026, 12, 24), DateTime(2026, 12, 24)),
      'il 24 dicembre',
    );
    expect(
      label(DateTime(2027, 1, 8), DateTime(2027, 1, 8)),
      'l’8 gennaio',
    );
    expect(
      label(DateTime(2026, 12, 24), DateTime(2026, 12, 31)),
      'dal 24 al 31 dicembre',
    );
    expect(
      label(DateTime(2026, 12, 28), DateTime(2027, 1, 3)),
      'dal 28 dicembre al 3 gennaio',
    );
    // L'anno si scrive solo quando la data è lontana.
    expect(
      label(DateTime(2027, 12, 24), DateTime(2027, 12, 31)),
      'dal 24 al 31 dicembre 2027',
    );
  });

  test('articoli davanti ai giorni', () {
    expect(theDayLabel(21), 'il 21');
    expect(theDayLabel(8), 'l’8');
    expect(theDayLabel(1), 'il 1°');
    expect(ofDayLabel(11), 'dell’11');
    expect(ofDayLabel(21), 'del 21');
    expect(toBeginningOfSentence(theDayLabel(8)), 'L’8');
  });

  test('i giorni si contano bene anche col cambio dell’ora', () {
    // Il 28 marzo 2027 dura 23 ore, il 25 ottobre 2026 ne dura 25.
    expect(daysUntil(DateTime(2027, 3, 28), DateTime(2027, 3, 29, 9)), -1);
    expect(daysUntil(DateTime(2026, 10, 26), DateTime(2026, 10, 25, 9)), 1);
    expect(
      offlineLabel(DateTime(2027, 3, 28, 21), DateTime(2027, 3, 29, 9)),
      'Senza connessione · dati di ieri',
    );
  });

  test('i nomi restano uniti solo se stanno su una riga', () {
    expect(keepNamesTogether('Luca Bianchi'), 'Luca\u00A0Bianchi');
    expect(
      keepNamesTogether('Maria Antonietta Esposito'),
      'Maria\u00A0Antonietta Esposito',
    );
    expect(
      keepNamesTogether('Alessandro Bianchi', longest: 17),
      'Alessandro Bianchi',
    );
    expect(keepNamesTogether('Geremia 49–50'), 'Geremia\u00A049–\u206050');
  });
}
