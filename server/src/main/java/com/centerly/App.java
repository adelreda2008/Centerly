package com.centerly;

import com.google.cloud.firestore.*;
import com.google.firebase.*;
import com.google.firebase.auth.FirebaseAuth;
import com.google.firebase.cloud.FirestoreClient;
import java.time.*;
import java.util.*;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.springframework.boot.*;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.RestClient;
import org.springframework.web.multipart.MultipartFile;
import org.springframework.web.server.ResponseStatusException;

@SpringBootApplication
@RestController
@CrossOrigin
@RequestMapping("/api")
public class App {
  static final ZoneId CAIRO = ZoneId.of("Africa/Cairo");

  public static void main(String[] args) throws Exception {
    FirebaseApp.initializeApp();
    SpringApplication.run(App.class, args);
  }

  Firestore db() { return FirestoreClient.getFirestore(); }

  static ResponseStatusException bad(String m) { return new ResponseStatusException(HttpStatus.BAD_REQUEST, m); }

  String uid(String h) throws Exception {
    return FirebaseAuth.getInstance().verifyIdToken(h.replace("Bearer ", "")).getUid();
  }

  Map<String, Object> get(String col, String id) throws Exception {
    return db().collection(col).document(id).get().get().getData();
  }

  /** يرجع ref (كود السنتر أو الطالب) لو الدور مسموح */
  String ref(String h, String... roles) throws Exception {
    var u = get("users", uid(h));
    if (u == null || !List.of(roles).contains(u.get("role")))
      throw new ResponseStatusException(HttpStatus.FORBIDDEN, "غير مسموح");
    return (String) u.get("ref");
  }

  static String name(Object n) {
    return String.valueOf(n).trim().replaceAll("\\s+", " ").replaceAll("[أإآ]", "ا").replace('ة', 'ه').replace('ى', 'ي');
  }

  static boolean knows(Map<String, Object> s, String given) {
    return phone(given).equals(phone(s.get("parentPhone"))) || phone(given).equals(phone(s.get("phone")));
  }

  static String phone(Object p) {
    String d = String.valueOf(p).replaceAll("\\D", "");
    return d.length() > 10 ? d.substring(d.length() - 10) : d;
  }

  Map<String, Object> link(String h, String role, String ref) throws Exception {
    db().collection("users").document(uid(h)).create(Map.of("role", role, "ref", ref)).get();
    return Map.of("role", role);
  }

  @GetMapping("/me")
  Map<String, Object> me(@RequestHeader("Authorization") String h) throws Exception {
    var u = get("users", uid(h));
    if (u == null) return Map.of();
    var info = get("center".equals(u.get("role")) ? "centers" : "students", (String) u.get("ref"));
    var out = new HashMap<>(u);
    if (info != null) out.put("name", info.get("name"));
    return out;
  }

  @PostMapping("/centers")
  Object center(@RequestHeader("Authorization") String h, @RequestBody Map<String, Object> b) throws Exception {
    if (get("users", uid(h)) != null) throw bad("الحساب مسجل قبل كده");
    String code = String.valueOf(10000 + new java.security.SecureRandom().nextInt(90000));
    db().collection("centers").document(code).create(b).get();
    return link(h, "center", code);
  }

  @PostMapping("/link/student")
  Object student(@RequestHeader("Authorization") String h, @RequestBody Map<String, String> b) throws Exception {
    String code = b.get("code").replace("#", "").toUpperCase().trim();
    var st = get("students", code);
    if (st == null || !phone(st.get("phone")).equals(phone(b.get("phone")))
        || !name(st.get("name")).equals(name(b.get("name"))))
      throw bad("البيانات مش مطابقة للي في السنتر");
    return link(h, "student", code);
  }

  List<String> kids(Map<String, Object> u) {
    var k = u.get("kids") instanceof List<?> l ? l.stream().map(String::valueOf).toList() : List.<String>of();
    return k.isEmpty() ? List.of((String) u.get("ref")) : k;
  }

  /** الطالب نفسه، أو ابن متربط بحساب ولي الأمر */
  String child(String h, String code) throws Exception {
    String own = ref(h, "student", "parent");
    if (code == null || code.equals(own)) return own;
    if (!kids(get("users", uid(h))).contains(code)) throw bad("الطالب مش مربوط بحسابك");
    return code;
  }

  @PostMapping("/link/child")
  Object addChild(@RequestHeader("Authorization") String h, @RequestBody Map<String, String> b) throws Exception {
    ref(h, "parent");
    String code = b.get("code").replace("#", "").toUpperCase();
    var s = get("students", code);
    if (s == null || !knows(s, b.get("phone"))) throw bad("الكود أو الرقم غلط");
    var list = new LinkedHashSet<>(kids(get("users", uid(h))));
    list.add(code);
    db().collection("users").document(uid(h)).update("kids", new ArrayList<>(list)).get();
    return Map.of("ok", true);
  }

  @GetMapping("/children")
  Object children(@RequestHeader("Authorization") String h) throws Exception {
    ref(h, "parent");
    var out = new ArrayList<Object>();
    for (String code : kids(get("users", uid(h)))) out.add(get("students", code));
    return out;
  }

  @PostMapping("/link/parent")
  Object parent(@RequestHeader("Authorization") String h, @RequestBody Map<String, String> b) throws Exception {
    String code = b.get("code").replace("#", "").toUpperCase();
    var s = get("students", code);
    if (s == null || !knows(s, b.get("phone"))) throw bad("الكود أو الرقم غلط");
    return link(h, "parent", code);
  }

  List<Map<String, Object>> where(String col, String field, String value) throws Exception {
    return db().collection(col).whereEqualTo(field, value).get().get().getDocuments()
        .stream().map(QueryDocumentSnapshot::getData).toList();
  }

  // ملف CSV من سيستم السنتر: طلاب أو درجات حسب العناوين
  @PostMapping("/import")
  Object importCsv(@RequestHeader("Authorization") String h, @RequestParam("file") MultipartFile f) throws Exception {
    String center = ref(h, "center");
    var lines = new String(f.getBytes(), java.nio.charset.StandardCharsets.UTF_8).replace("\uFEFF", "").split("\\R");
    String sep = lines[0].contains(";") ? ";" : ",";
    var head = Arrays.stream(lines[0].split(sep)).map(String::trim).toList();
    boolean grades = head.contains("subject");
    var need = grades ? List.of("code", "subject", "score", "date") : List.of("code", "name", "phone", "parentPhone", "grade", "status");
    if (!head.containsAll(need)) throw bad("لازم العناوين دي: " + String.join(",", need));
    int ok = 0;
    var skipped = new ArrayList<Integer>();
    for (int n = 1; n < lines.length; n++) {
      var cells = lines[n].split(sep, -1);
      var row = new HashMap<String, Object>();
      for (String k : need) {
        int i = head.indexOf(k);
        row.put(k, i < cells.length ? cells[i].trim() : "");
      }
      String code = String.valueOf(row.get("code")).replace("#", "").toUpperCase();
      if (!code.matches("[A-Z0-9-]{3,20}") || row.containsValue("")) { skipped.add(n + 1); continue; }
      var s = get("students", code);
      if (grades) {
        if (s == null || !center.equals(s.get("center"))) { skipped.add(n + 1); continue; }
        row.put("student", code);
        String id = (code + "_" + row.get("subject") + "_" + row.get("date")).replace("/", "-");
        db().collection("grades").document(id).set(row).get();
      } else {
        if (s != null && !center.equals(s.get("center"))) { skipped.add(n + 1); continue; }
        row.put("code", code);
        row.put("center", center);
        row.put("since", s == null ? LocalDate.now(CAIRO).toString() : s.get("since"));
        db().collection("students").document(code).set(row).get();
      }
      ok++;
    }
    return Map.of("text", "اترفع " + ok + " صف" + (skipped.isEmpty() ? "" : "، واتسابت الصفوف رقم " + skipped));
  }

  @GetMapping("/grades")
  List<Map<String, Object>> grades(@RequestHeader("Authorization") String h, @RequestParam(required = false) String child) throws Exception {
    return where("grades", "student", child(h, child)).stream()
        .sorted(Comparator.comparing((Map<String, Object> m) -> String.valueOf(m.get("date"))).reversed()).toList();
  }

  // ملحوظة: الغياب = أي يوم من غير مسح منذ إضافة الطالب (ما عدا الجمعة)
  @GetMapping("/attendance")
  Object attendance(@RequestHeader("Authorization") String h, @RequestParam(required = false) String child) throws Exception {
    String id = child(h, child);
    var days = new HashMap<Object, Map<String, Object>>();
    for (var a : where("attendance", "student", id)) days.put(a.get("date"), a);
    var since = LocalDate.parse((String) get("students", id).get("since"));
    var out = new ArrayList<Map<String, Object>>();
    for (var d = LocalDate.now(CAIRO); !d.isBefore(since) && out.size() < 60; d = d.minusDays(1)) {
      var a = days.get(d.toString());
      if (a != null) { a.put("status", "حاضر"); out.add(a); }
      else if (d.getDayOfWeek() != DayOfWeek.FRIDAY) out.add(Map.of("date", d.toString(), "status", "غائب"));
    }
    return out;
  }

  String sign(String data) throws Exception {
    var mac = Mac.getInstance("HmacSHA256");
    String secret = System.getenv("QR_SECRET");
    mac.init(new SecretKeySpec(secret.getBytes(), "HmacSHA256"));
    return Base64.getUrlEncoder().encodeToString(mac.doFinal(data.getBytes()));
  }

  static long window() { return System.currentTimeMillis() / (1000 * Long.parseLong(System.getenv().getOrDefault("QR_SECONDS", "10"))); }

  @GetMapping("/qr")
  Object qr(@RequestHeader("Authorization") String h, @RequestParam String type) throws Exception {
    String c = ref(h, "center");
    if (!type.equals("in") && !type.equals("out")) throw bad("نوع غير صحيح");
    String data = c + ":" + type + ":" + window();
    return Map.of("qr", data + ":" + sign(data), "code", c);
  }

  @PostMapping("/scan")
  Object scan(@RequestHeader("Authorization") String h, @RequestBody Map<String, String> b) throws Exception {
    String id = ref(h, "student");
    String[] p = b.get("qr").split(":");
    if (p.length != 4 || !sign(p[0] + ":" + p[1] + ":" + p[2]).equals(p[3]) || window() - Long.parseLong(p[2]) > 1)
      throw bad("الرمز انتهى، امسح تاني");
    if (!p[0].equals(get("students", id).get("center"))) throw bad("ده مش السنتر بتاعك");
    return record(id, p[1]);
  }

  Map<String, Object> record(String id, String type) throws Exception {
    String date = LocalDate.now(CAIRO).toString();
    String time = LocalTime.now(CAIRO).toString().substring(0, 5);
    var doc = db().collection("attendance").document(id + "_" + date);
    var old = doc.get().get();
    boolean in = "in".equals(type);
    if (in && old.exists()) throw bad("الحضور متسجل");
    if (!in && (!old.exists() || old.get("out") != null)) throw bad("مفيش حضور مفتوح");
    var v = new HashMap<String, Object>(Map.of("student", id, "date", date));
    v.put(in ? "in" : "out", time);
    doc.set(v, SetOptions.merge()).get();
    return v;
  }

  Map<String, String> gemini(List<Object> parts) {
    String model = System.getenv().getOrDefault("GEMINI_MODEL", "gemini-3.8-flash");
    Map<?, ?> r = RestClient.create().post()
        .uri("https://generativelanguage.googleapis.com/v1beta/models/" + model + ":generateContent")
        .header("x-goog-api-key", System.getenv("GEMINI_API_KEY"))
        .contentType(MediaType.APPLICATION_JSON)
        .body(Map.of("contents", List.of(Map.of("parts", parts))))
        .retrieve().body(Map.class);
    var content = (Map<?, ?>) ((Map<?, ?>) ((List<?>) r.get("candidates")).get(0)).get("content");
    return Map.of("text", (String) ((Map<?, ?>) ((List<?>) content.get("parts")).get(0)).get("text"));
  }

  @GetMapping("/advice")
  Object advice(@RequestHeader("Authorization") String h) throws Exception {
    var list = grades(h, null).stream().map(g -> g.get("subject") + " " + g.get("score") + " " + g.get("date")).toList();
    if (list.isEmpty()) throw bad("لسه مفيش درجات");
    return gemini(List.of(Map.of("text", "دي درجات طالب: " + list + ". قوله بالمصري باختصار يشد في أنهي مواد وإزاي.")));
  }

  @PostMapping("/explain")
  Object explain(@RequestHeader("Authorization") String h, @RequestParam("file") MultipartFile f) throws Exception {
    ref(h, "student");
    return gemini(List.of(
        Map.of("inline_data", Map.of("mime_type", "application/pdf", "data", Base64.getEncoder().encodeToString(f.getBytes()))),
        Map.of("text", "اشرح الملف ده لطالب بالمصري، وبعدين هات أمثلة ومسائل بحلها.")));
  }
}
