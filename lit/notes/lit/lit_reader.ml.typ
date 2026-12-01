#import "/reader/book.typ": card-source, chunk
#show: card-source

= 从观察到 HTML 阅读器 <lit:lit_reader.ml>

Typst 排版卡片正文。渲染器把观察中的标题、归属与图谱关系交给 Typst，生成与 `wiki-ocaml` 一致的卡片树、反链页脚、搜索面板、内联字体与代码折叠块。

#chunk(id: <source-lit-lit-reader-ml>)[
```ocaml
open Ospero.Core
open Lit_model

let escape text = String.to_seq text |> List.of_seq |> List.map (function
  | '&' -> "&amp;" | '<' -> "&lt;" | '>' -> "&gt;" | '"' -> "&quot;"
  | c -> String.make 1 c) |> String.concat ""

let json_string s = Yojson.Safe.to_string (`String s)

let safe_json json =
  Str.global_replace (Str.regexp_string "<") "\\u003c" (Yojson.Safe.to_string json)

let base64_encode s =
  let table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/" in
  let len = String.length s in
  let buf = Buffer.create (((len + 2) / 3) * 4) in
  let rec loop i =
    if i >= len then Buffer.contents buf else
    let b0 = Char.code s.[i] in
    let b1 = if i + 1 < len then Char.code s.[i + 1] else 0 in
    let b2 = if i + 2 < len then Char.code s.[i + 2] else 0 in
    let n = (b0 lsl 16) lor (b1 lsl 8) lor b2 in
    Buffer.add_char buf table.[(n lsr 18) land 63];
    Buffer.add_char buf table.[(n lsr 12) land 63];
    Buffer.add_char buf (if i + 1 < len then table.[(n lsr 6) land 63] else '=');
    Buffer.add_char buf (if i + 2 < len then table.[n land 63] else '=');
    loop (i + 3) in
  loop 0

let inline_fonts reader_dir css =
  let re = Str.regexp {|url("\./fonts/\([^"]+\)")|} in
  Str.global_substitute re (fun text ->
    let name = Str.matched_group 1 text in
    let path = Filename.concat (Filename.concat reader_dir "fonts") name in
    if Sys.file_exists path then
      "url(\"data:font/woff2;base64," ^ base64_encode (read path) ^ "\")"
    else Str.matched_string text) css

let dedup items =
  let seen = Hashtbl.create 16 in
  List.filter (fun item ->
    if Hashtbl.mem seen item then false
    else (Hashtbl.add seen item (); true)) items

(* Ask Typst to render each original file in its own scope, with the book's
   show rule surrounding the result. The generated document uses stdin and
   can resolve each file's imports relative to that file. *)
let compile workspace registry source =
  let input = Filename.temp_file "lit-reader" ".typ" in
  let output = Filename.temp_file "lit-reader" ".html" in
  Fun.protect ~finally:(fun () -> Sys.remove input; Sys.remove output) (fun () ->
    Out_channel.with_open_bin input (fun oc -> output_string oc source);
    let input_fd = Unix.openfile input [Unix.O_RDONLY] 0 in
    let output_fd = Unix.openfile output [Unix.O_WRONLY; Unix.O_TRUNC] 0 in
    let argv = [|"typst"; "compile"; "--root"; workspace; "--features"; "html";
      "--format"; "html"; "--input"; "lit-registry=" ^ registry; "-"; "-"|] in
    let pid = Fun.protect ~finally:(fun () -> Unix.close input_fd; Unix.close output_fd)
      (fun () -> Unix.create_process "typst" argv input_fd output_fd Unix.stderr) in
    match Unix.waitpid [] pid with
    | _, Unix.WEXITED 0 -> read output
    | _ -> fail "Typst could not render the book")

let owner obs id =
  match O.generated_from obs id with
  | Some (Some generation) -> generation.source
  | _ -> fail "chunk %s has no owning card" (id_name id)

let chunk_typst out obs splices card =
  let id = id_name card.id in
  let summary = Option.value card.target ~default:id in
  let meta = match card.target with
    | Some _ -> "tangle · " ^ card.language
    | None -> card.language in
  let raw_buf = Buffer.create 256 in
  List.iter (function
    | Code lines -> List.iter (fun line -> Buffer.add_string raw_buf line.P.value) lines
    | Include_code { target; padding } ->
        let target = target.P.value in
        let k = Hashtbl.length splices in
        let block = escape (id_name target) and owner_card = escape (id_name (owner obs target)) in
        let pad = escape padding in
        let link = Printf.sprintf
          "<a href=\"#stack=%s&amp;block=%s\" data-card=\"%s\" data-block=\"%s\" data-padding=\"%s\">%s&lt;&lt;%s&gt;&gt;</a>"
          owner_card block owner_card block pad pad block in
        Hashtbl.add splices k link;
        Printf.bprintf raw_buf "LITSPLICE%dEND\n" k) card.pieces;
  let attrs = match card.target with
    | Some path -> Printf.sprintf "(class: \"code\", open: \"\", \"data-block\": %s, \"data-target\": %s, \"data-lang\": %s)"
        (json_string id) (json_string path) (json_string card.language)
    | None -> Printf.sprintf "(class: \"code\", open: \"\", \"data-block\": %s, \"data-lang\": %s)"
        (json_string id) (json_string card.language) in
  Printf.bprintf out
    "#html.elem(\"details\", attrs: %s)[#html.elem(\"summary\")[#html.elem(\"span\", attrs: (class: \"code-name\"), %s)#html.elem(\"span\", attrs: (class: \"code-meta\"), %s)]#raw(lang: %s, block: true, %s)]"
    attrs (json_string summary) (json_string meta) (json_string card.language) (json_string (Buffer.contents raw_buf))

let render workspace obs chunks =
  let graph = O.graph obs in
  let vertices = Graph.vertices graph in
  let titles = Hashtbl.create (List.length vertices) in
  let registry = vertices |> List.map (fun (v : _ Graph.note Graph.vertex) ->
    let id = id_name v.id in
    Hashtbl.replace titles id v.note.title.text;
    let card, block = match v.note.metadata with
      | Ok (Some _) -> id_name (owner obs v.id), `String id
      | _ -> id, `Null in
    id, `Assoc ["title", `String v.note.title.text; "card", `String card; "block", block]) in
  let registry = Yojson.Safe.to_string (`Assoc registry) in
  let chunks_by_id = Hashtbl.create (List.length chunks) in
  let card_chunks = Hashtbl.create 32 in
  let card_targets = Hashtbl.create 32 in
  List.iter (fun card ->
    let cid = id_name card.id in
    let owner_id = id_name (owner obs card.id) in
    Hashtbl.add chunks_by_id cid card;
    Hashtbl.replace card_chunks owner_id (card :: Option.value (Hashtbl.find_opt card_chunks owner_id) ~default:[]);
    Option.iter (fun target ->
      Hashtbl.replace card_targets owner_id
        (target :: Option.value (Hashtbl.find_opt card_targets owner_id) ~default:[])) card.target) chunks;
  let splices = Hashtbl.create 64 in
  let notes = vertices |> List.filter_map (fun (v : _ Graph.note Graph.vertex) ->
    match v.note.metadata with
    | Ok None -> Some (v.id, id_name v.id, v.note.title.text)
    | _ -> None) in
  let home, notes = List.partition (fun (_, id, _) -> id = "home") notes in
  let home_id, title = match home with
    | [(vid, "home", title)] -> vid, title
    | _ -> fail "index.typ must declare one card named home" in
  let all_prose = (home_id, "home", title) :: notes in
  let prose_order = List.map (fun (_, id, _) -> id) all_prose in
  let prose_set = Hashtbl.create (List.length all_prose) in
  List.iter (fun (_, id, _) -> Hashtbl.replace prose_set id ()) all_prose;
  let prose_owner vid =
    let id = id_name vid in
    if Hashtbl.mem prose_set id then id else id_name (owner obs vid) in
  let prose_edges =
    let graph_edges = Graph.edges graph |> List.filter_map (fun (e : relation Graph.edge) ->
      let s = prose_owner e.source and t = prose_owner e.target in
      if s <> t && Hashtbl.mem prose_set s && Hashtbl.mem prose_set t then
        Some (s, t, e.relation = Embed)
      else None) in
    let nested_edges = all_prose |> List.filter_map (fun (vid, id, _) ->
      match O.generated_from obs vid with
      | Some (Some gen) ->
          let p = prose_owner gen.source in
          if p <> id && Hashtbl.mem prose_set p then Some (p, id, true) else None
      | _ -> None) in
    graph_edges @ nested_edges in
  let select f = dedup (List.filter_map f prose_edges) in
  let links_of id = select (fun (s, t, _) -> if s = id then Some t else None) in
  let backlinks_of id = select (fun (s, t, _) -> if t = id then Some s else None) in
  let parents_of id = select (fun (s, t, inc) -> if t = id && inc then Some s else None) in
  let context_of id =
    let visited = Hashtbl.create 16 and roots = Hashtbl.create 4 in
    let rec visit node =
      if not (Hashtbl.mem visited node) then begin
        Hashtbl.add visited node ();
        match parents_of node with
        | [] -> Hashtbl.replace roots node ()
        | ps -> List.iter visit ps
      end in
    List.iter visit (parents_of id);
    Hashtbl.remove roots id;
    List.filter (Hashtbl.mem roots) prose_order in
  let files = Hashtbl.create 32 in
  let slice (span : P.span) =
    let text = match Hashtbl.find_opt files span.file with
      | Some text -> text
      | None -> let text = read span.file in Hashtbl.add files span.file text; text in
    String.sub text span.start (span.stop - span.start) in
  let slug out id =
    let href = if id = "home" then "#" else "#stack=" ^ id in
    Printf.bprintf out
      "#html.elem(\"span\", attrs: (class: \"slug\"))[#html.elem(\"span\", attrs: (class: \"zk-link\", \"data-zk-source\": %s, \"data-zk-target\": %s))[#html.elem(\"a\", attrs: (href: %s, \"data-card\": %s), %s)]]"
      (json_string id) (json_string id) (json_string href) (json_string id) (json_string ("[" ^ id ^ "]")) in
  let embed_id out id =
    let target_title = Option.value (Hashtbl.find_opt titles id) ~default:id in
    Printf.bprintf out
      "#html.elem(\"section\", attrs: (class: \"block\", \"data-zk-node\": %s))[#html.elem(\"details\", attrs: (\"data-embed\": %s, \"data-zk-include\": %s, \"data-zk-level\": \"2\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h2\")[#(%s) "
      (json_string id) (json_string id) (json_string id) (json_string target_title);
    slug out id;
    Buffer.add_string out "]]]]]" in
  let embed out target = embed_id out (id_name target) in
  let backmatter_group out heading ids =
    if ids <> [] then begin
      Printf.bprintf out
        "#html.elem(\"section\", attrs: (class: \"block\"))[#html.elem(\"details\", attrs: (open: \"\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h1\", %s)]]"
        (json_string heading);
      List.iter (embed_id out) ids;
      Buffer.add_string out "]]"
    end in
  let article out vid id heading_title =
    let ctx = context_of id and bl = backlinks_of id and rel = links_of id in
    Printf.bprintf out
      "#html.elem(\"article\")[#html.elem(\"section\", attrs: (\"data-zk-node\": %s))[#html.elem(\"details\", attrs: (open: \"\", \"data-zk-view\": \"preview expand\"))[#html.elem(\"summary\")[#html.elem(\"header\")[#html.elem(\"h1\")[#(%s) "
      (json_string id) (json_string heading_title);
    slug out id;
    Buffer.add_string out "]]]#html.elem(\"div\", attrs: (\"data-zk-main\": \"\"))[\n";
    Option.value (O.body obs vid) ~default:[] |> List.iter (fun (part : _ P.located) ->
      match part.value, part.span with
      | O.Observed.Text text, _ -> Buffer.add_string out text.text
      | O.Observed.Consume (Code_piece _), _ -> ()
      | O.Observed.Consume (Chunk_ref cid), _ ->
          let name = id_name cid in
          (match Hashtbl.find_opt chunks_by_id name with
           | Some card -> chunk_typst out obs splices card
           | None -> fail "rendered unknown chunk %s" name)
      | O.Observed.Consume (Nested_card cid), _ ->
          Buffer.add_char out '\n';
          embed out cid;
          Buffer.add_char out '\n'
      | O.Observed.Consume (Embed_card _), Some span -> Buffer.add_string out (slice span)
      | O.Observed.Consume (Embed_card cid), None -> embed out cid
      | O.Observed.Consume (Link_ref _), Some span -> Buffer.add_string out (slice span)
      | O.Observed.Consume (Link_ref cid), None ->
          Printf.bprintf out "#card-link(label(%s), auto)" (json_string (id_name cid)));
    Buffer.add_string out "\n]]#html.elem(\"footer\")[";
    backmatter_group out "Context" ctx;
    if id <> "home" then begin
      backmatter_group out "Backlinks" bl;
      backmatter_group out "Related" rel
    end;
    Buffer.add_string out "]]]\n" in
  let source = Buffer.create 4096 in
  Buffer.add_string source "#import \"/reader/book.typ\": card-link, card-links, include-note, source-index\n#set text(lang: \"zh\")\n#show heading: it => html.elem(\"h\" + str(calc.min(6, it.level)), it.body)\n#show: card-links\n";
  Buffer.add_string source "#html.elem(\"main\", attrs: (class: \"zk-stack\"))[\n#html.elem(\"section\", attrs: (class: \"zk-pane\", \"data-node\": \"home\"))[\n";
  article source home_id "home" title;
  Buffer.add_string source "]\n]\n";
  List.iter (fun (vid, id, card_title) ->
    Printf.bprintf source "#html.elem(\"template\", attrs: (\"data-id\": %s))[\n" (json_string id);
    article source vid id card_title;
    Buffer.add_string source "]\n") notes;
  let html = compile workspace registry (Buffer.contents source) in
  let splice_re = Str.regexp {|\(<span[^>]*>\|<strong>\|<em>\)*LITSPLICE\([0-9]+\)END\(</span>\|</strong>\|</em>\)*|} in
  let html = Str.global_substitute splice_re (fun html ->
    let k = int_of_string (Str.matched_group 2 html) in
    Hashtbl.find splices k) html in
  let manifest =
    let prose_items = List.map (fun (_, id, card_title) ->
      let targets = dedup (List.rev (Option.value (Hashtbl.find_opt card_targets id) ~default:[])) in
      let chunk_count = List.length (Option.value (Hashtbl.find_opt card_chunks id) ~default:[]) in
      `Assoc [
        "kind", `String "card";
        "id", `String id;
        "title", `String card_title;
        "card", `String id;
        "targets", `List (List.map (fun s -> `String s) targets);
        "chunks", `Int chunk_count;
        "context", `List (List.map (fun s -> `String s) (context_of id));
        "backlinks", `List (List.map (fun s -> `String s) (backlinks_of id));
        "links", `List (List.map (fun s -> `String s) (links_of id));
      ]) all_prose in
    let chunk_items = List.map (fun card ->
      let cid = id_name card.id in
      let owner_id = id_name (owner obs card.id) in
      let label = Option.value card.target ~default:cid in
      `Assoc [
        "kind", `String "chunk";
        "id", `String cid;
        "title", `String label;
        "card", `String owner_id;
        "block", `String cid;
        "target", (match card.target with Some p -> `String p | None -> `Null);
      ]) chunks in
    `List (prose_items @ chunk_items) in
  let reader_dir = Filename.concat workspace "reader" in
  let assets name = read (Filename.concat reader_dir name) in
  let css = inline_fonts reader_dir (assets "reader.css") in
  let replace tag text html = Str.replace_first (Str.regexp_string tag) text html in
  let inject tag content html =
    let i = Str.search_forward (Str.regexp_string tag) html 0 in
    String.sub html 0 i ^ content ^ String.sub html i (String.length html - i) in
  let bar =
    "<body><header class=\"zk-bar\">"
    ^ "<a class=\"zk-home\" href=\"#\" title=\"回到导览\">« Ospero</a>"
    ^ "<button class=\"zk-search\" type=\"button\" title=\"搜索卡片\">Search <kbd>⌘K</kbd></button>"
    ^ "</header>" in
  let palette =
    "<dialog class=\"zk-palette\" aria-label=\"搜索卡片\">"
    ^ "<input type=\"text\" placeholder=\"输入卡片标题、ID 或目标文件…\" autocomplete=\"off\">"
    ^ "<ul role=\"listbox\"></ul>"
    ^ "</dialog>" in
  html
  |> replace "<body>" bar
  |> inject "</head>" ("<title>" ^ escape title ^ " · Ospero</title><style>" ^ css ^ "</style>")
  |> inject "</body>" (palette ^ "<script type=\"application/json\" id=\"zk-manifest\">" ^ safe_json manifest ^ "</script><script>" ^ assets "reader.js" ^ "</script>")
```
]

#chunk(id: <file-lit-lit-reader-ml>, target: "lit/lit_reader.ml")[
```ocaml
<<source-lit-lit-reader-ml>>
```
]
