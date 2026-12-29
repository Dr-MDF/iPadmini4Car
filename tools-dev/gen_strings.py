#!/usr/bin/env python3
# iPadmini4Car by Dr.MDF - MIT License
# Generates CarHome/Resources/<lang>.lproj/{Localizable,InfoPlist}.strings.
# Add a language: add a column below and rerun.
import os
KEYS = ["Car", "Language", "Battery %d%%", "  ·  Too hot! Move it out of the sun", "Nothing playing", "Loading…",
        "⌄  Scroll down for places and calls", "Shortcuts", "Navigation: %@ ▾", "Navigation app",
        "Drag to reorder · Long-press to remove · Places come from your Waze favorites", "Recent calls",
        "Contact", "Show hidden Waze places", "Remove contact", "Hide (stays in Waze)", "Home", "Work", "Calls"]
T = {
"en": KEYS,
"he": ["רכב", "שפה", "סוללה %d%%", "  ·  חם מדי! להוציא מהשמש", "שום דבר לא מתנגן", "טוען…",
       "⌄  גלול למטה למקומות ולשיחות", "קיצורים", "ניווט: %@ ▾", "אפליקציית ניווט",
       "גרירה מסדרת · לחיצה ארוכה מסירה · מקומות מגיעים מהשמורים ב-Waze", "שיחות אחרונות",
       "איש קשר", "להחזיר מקומות מוסתרים מ-Waze", "להסיר איש קשר", "להסתיר (נשאר ב-Waze)", "הביתה", "לעבודה", "שיחות"],
"ar": ["السيارة", "اللغة", "البطارية %d%%", "  ·  ساخن جدًا! أبعده عن الشمس", "لا شيء قيد التشغيل", "جارٍ التحميل…",
       "⌄  مرّر للأسفل للأماكن والمكالمات", "اختصارات", "الملاحة: %@ ▾", "تطبيق الملاحة",
       "اسحب لإعادة الترتيب · اضغط مطولًا للإزالة · الأماكن من مفضلات Waze", "المكالمات الأخيرة",
       "جهة اتصال", "إظهار أماكن Waze المخفية", "إزالة جهة الاتصال", "إخفاء (يبقى في Waze)", "المنزل", "العمل", "المكالمات"],
"ru": ["Авто", "Язык", "Батарея %d%%", "  ·  Слишком жарко! Уберите с солнца", "Ничего не играет", "Загрузка…",
       "⌄  Прокрутите вниз: места и звонки", "Ярлыки", "Навигация: %@ ▾", "Приложение навигации",
       "Перетащите для порядка · Долгое нажатие — удалить · Места из избранного Waze", "Недавние звонки",
       "Контакт", "Показать скрытые места Waze", "Удалить контакт", "Скрыть (останется в Waze)", "Домой", "На работу", "Звонки"],
"uk": ["Авто", "Мова", "Батарея %d%%", "  ·  Занадто гаряче! Приберіть із сонця", "Нічого не грає", "Завантаження…",
       "⌄  Прокрутіть униз: місця й дзвінки", "Ярлики", "Навігація: %@ ▾", "Застосунок навігації",
       "Перетягніть для порядку · Довге натискання — видалити · Місця з обраного Waze", "Останні дзвінки",
       "Контакт", "Показати приховані місця Waze", "Видалити контакт", "Приховати (залишиться у Waze)", "Додому", "На роботу", "Дзвінки"],
"es": ["Coche", "Idioma", "Batería %d%%", "  ·  ¡Demasiado caliente! Apártalo del sol", "No se reproduce nada", "Cargando…",
       "⌄  Desliza hacia abajo para lugares y llamadas", "Atajos", "Navegación: %@ ▾", "App de navegación",
       "Arrastra para ordenar · Mantén pulsado para quitar · Los lugares vienen de tus favoritos de Waze", "Llamadas recientes",
       "Contacto", "Mostrar lugares ocultos de Waze", "Quitar contacto", "Ocultar (sigue en Waze)", "Casa", "Trabajo", "Llamadas"],
"fr": ["Voiture", "Langue", "Batterie %d%%", "  ·  Trop chaud ! Éloignez-le du soleil", "Aucune lecture", "Chargement…",
       "⌄  Faites défiler pour les lieux et appels", "Raccourcis", "Navigation : %@ ▾", "App de navigation",
       "Glisser pour réordonner · Appui long pour retirer · Lieux issus de vos favoris Waze", "Appels récents",
       "Contact", "Afficher les lieux Waze masqués", "Retirer le contact", "Masquer (reste dans Waze)", "Domicile", "Travail", "Appels"],
"de": ["Auto", "Sprache", "Akku %d%%", "  ·  Zu heiß! Aus der Sonne nehmen", "Keine Wiedergabe", "Lädt…",
       "⌄  Nach unten für Orte und Anrufe", "Kurzbefehle", "Navigation: %@ ▾", "Navigations-App",
       "Ziehen zum Sortieren · Lang drücken zum Entfernen · Orte aus deinen Waze-Favoriten", "Letzte Anrufe",
       "Kontakt", "Ausgeblendete Waze-Orte zeigen", "Kontakt entfernen", "Ausblenden (bleibt in Waze)", "Zuhause", "Arbeit", "Anrufe"],
"it": ["Auto", "Lingua", "Batteria %d%%", "  ·  Troppo caldo! Toglilo dal sole", "Nessuna riproduzione", "Caricamento…",
       "⌄  Scorri giù per luoghi e chiamate", "Scorciatoie", "Navigazione: %@ ▾", "App di navigazione",
       "Trascina per riordinare · Tieni premuto per rimuovere · Luoghi dai preferiti di Waze", "Chiamate recenti",
       "Contatto", "Mostra luoghi Waze nascosti", "Rimuovi contatto", "Nascondi (resta in Waze)", "Casa", "Lavoro", "Chiamate"],
"pt": ["Carro", "Idioma", "Bateria %d%%", "  ·  Muito quente! Tire do sol", "Nada a tocar", "A carregar…",
       "⌄  Deslize para baixo para locais e chamadas", "Atalhos", "Navegação: %@ ▾", "App de navegação",
       "Arraste para ordenar · Toque longo para remover · Locais dos favoritos do Waze", "Chamadas recentes",
       "Contato", "Mostrar locais ocultos do Waze", "Remover contato", "Ocultar (fica no Waze)", "Casa", "Trabalho", "Chamadas"],
"tr": ["Araba", "Dil", "Pil %%%d", "  ·  Çok sıcak! Güneşten uzaklaştırın", "Çalan bir şey yok", "Yükleniyor…",
       "⌄  Yerler ve aramalar için aşağı kaydırın", "Kısayollar", "Navigasyon: %@ ▾", "Navigasyon uygulaması",
       "Sıralamak için sürükleyin · Kaldırmak için basılı tutun · Yerler Waze favorilerinizden gelir", "Son aramalar",
       "Kişi", "Gizli Waze yerlerini göster", "Kişiyi kaldır", "Gizle (Waze'de kalır)", "Ev", "İş", "Aramalar"],
"pl": ["Auto", "Język", "Bateria %d%%", "  ·  Za gorąco! Zabierz ze słońca", "Nic nie gra", "Ładowanie…",
       "⌄  Przewiń w dół: miejsca i połączenia", "Skróty", "Nawigacja: %@ ▾", "Aplikacja nawigacyjna",
       "Przeciągnij, aby zmienić kolejność · Przytrzymaj, aby usunąć · Miejsca z ulubionych Waze", "Ostatnie połączenia",
       "Kontakt", "Pokaż ukryte miejsca Waze", "Usuń kontakt", "Ukryj (zostaje w Waze)", "Dom", "Praca", "Połączenia"],
"nl": ["Auto", "Taal", "Batterij %d%%", "  ·  Te heet! Uit de zon halen", "Er speelt niets", "Laden…",
       "⌄  Scroll omlaag voor plaatsen en oproepen", "Snelkoppelingen", "Navigatie: %@ ▾", "Navigatie-app",
       "Sleep om te ordenen · Houd ingedrukt om te verwijderen · Plaatsen uit je Waze-favorieten", "Recente oproepen",
       "Contact", "Verborgen Waze-plaatsen tonen", "Contact verwijderen", "Verbergen (blijft in Waze)", "Thuis", "Werk", "Gesprekken"],
"zh-Hans": ["汽车", "语言", "电池 %d%%", "  ·  温度过高！请移出阳光", "未在播放", "正在载入…",
       "⌄  向下滚动查看地点和通话", "快捷方式", "导航：%@ ▾", "导航应用",
       "拖动以排序 · 长按以移除 · 地点来自你的 Waze 收藏", "最近通话",
       "联系人", "显示隐藏的 Waze 地点", "移除联系人", "隐藏（保留在 Waze 中）", "家", "公司", "通话"],
"ja": ["カー", "言語", "バッテリー %d%%", "  ·  高温です！日なたから移動してください", "再生していません", "読み込み中…",
       "⌄  下にスクロールして場所と通話", "ショートカット", "ナビ：%@ ▾", "ナビアプリ",
       "ドラッグで並べ替え · 長押しで削除 · 場所はWazeのお気に入りから", "最近の通話",
       "連絡先", "非表示のWaze地点を表示", "連絡先を削除", "非表示（Wazeには残る）", "自宅", "職場", "通話"],
"ko": ["자동차", "언어", "배터리 %d%%", "  ·  너무 뜨겁습니다! 햇빛을 피하세요", "재생 중인 항목 없음", "불러오는 중…",
       "⌄  아래로 스크롤해 장소와 통화 보기", "단축키", "내비게이션: %@ ▾", "내비게이션 앱",
       "드래그해 순서 변경 · 길게 눌러 제거 · 장소는 Waze 즐겨찾기에서", "최근 통화",
       "연락처", "숨긴 Waze 장소 보기", "연락처 제거", "숨기기 (Waze에는 유지)", "집", "직장", "통화"],
}
def esc(s): return s.replace("\\", "\\\\").replace('"', '\\"')
root = os.path.join(os.path.dirname(__file__), "..", "CarHome", "Resources")
for lang, vals in T.items():
    assert len(vals) == len(KEYS), lang
    d = os.path.join(root, lang + ".lproj"); os.makedirs(d, exist_ok=True)
    with open(os.path.join(d, "Localizable.strings"), "w", encoding="utf-8") as f:
        for k, v in zip(KEYS[1:], vals[1:]): f.write('"%s" = "%s";\n' % (esc(k), esc(v)))
    with open(os.path.join(d, "InfoPlist.strings"), "w", encoding="utf-8") as f:
        f.write('"CFBundleDisplayName" = "%s";\n' % esc(vals[0]))
print(len(T), "languages")
