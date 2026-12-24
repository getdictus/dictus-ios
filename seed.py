import datetime, json, sys
now = datetime.datetime.now().astimezone()
def record(n, days, hour, text, lang="fr", **more):
    at = (now - datetime.timedelta(days=days)).replace(hour=hour, minute=5, second=0, microsecond=0)
    return dict(id=f"6F1B2C3D-0000-4000-8000-0000000013{n}", text=text, language=lang, durationSeconds=8,
                createdAt=at.astimezone(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"), sttProvider="PK", **more)
long = "Compte rendu de la réunion : le client valide la maquette et attend les textes avant vendredi. " * 25
json.dump([
    record(70, 0, 0, "Rappeler le garage demain matin, et confirmer la salle pour la réunion de lundi."),
    record(71, 1, 18, "Bonjour, je serai en retard ce soir, ne m’attendez pas pour dîner.", source="sharedFile",
           summary="Sera en retard ce soir.", summaryModeIdentifier="summary", openedAt="2026-12-01T09:00:00Z"),
    record(72, 1, 9, "Acheter du pain."),
    record(73, 9, 11, long.strip()),
    record(74, 400, 11, "Liste de courses : œufs, lait, tomates."),
], open(sys.argv[1], "w"), ensure_ascii=False)
