import { useState } from "react";
import type { LibraryPayload } from "@/lib/types";
import { ArtistPortrait, CoverArtwork } from "./EditorialUI";

export function ArchiveReader({ archive, saved, failed, retry }: {
  archive: LibraryPayload; saved: number; failed: boolean; retry: () => void;
}) {
  const [section, select] = useState<keyof LibraryPayload>("albums");
  const [query, search] = useState("");
  const [limit, more] = useState(40);
  const rows = archive[section].filter(row =>
    ("title" in row ? row.title + " " + row.artistName : row.name).toLowerCase().includes(query.toLowerCase()));
  return <div className="crate-shell"><main className="crate-container screen-pad">
    <h1 className="serif-display">Library</h1>
    <div role="status" style={{display:"flex",alignItems:"center",gap:12,marginBlock:14}}>
      <small style={{flex:1,color:"var(--ink-secondary)"}}>
        {failed ? "Offline copy · " + new Date(saved).toLocaleString() : "Refreshing your archive…"} · Read only
      </small>
      {failed && <button className="btn-outline" onClick={retry}>Retry</button>}
    </div>
    <div className="sp-sections" role="group" aria-label="Library">
      {(["albums","artists","songs","shelves"] as const).map(k =>
        <button className="btn-plain" key={k} aria-pressed={section === k}
          onClick={() => { select(k); search(""); more(40); }}>{k[0].toUpperCase()+k.slice(1)}</button>)}
    </div>
    <input type="search" className="crate-input" placeholder="Search your archive" aria-label="Search your archive"
      value={query} onChange={e => { search(e.target.value); more(40); }} />
    {!rows.length && <p>No matches in this section.</p>}
    {rows.slice(0,limit).map(row => <details key={section+row.id} style={{borderBottom:"1px solid var(--rule)",paddingBlock:12,overflowWrap:"anywhere"}}>
      <summary style={{cursor:"pointer",display:"flex",alignItems:"center",gap:12}}>
        {"title" in row ? <CoverArtwork title={row.title} artist={row.artistName} artworkURL={row.artworkURL} seed={row.artworkSeed} size={52} radius={5}/> :
          "imageURL" in row && <ArtistPortrait name={row.name} imageURL={row.imageURL} seed={row.artworkSeed} size={52}/>}
        <span className="serif-tile">{"title" in row ? row.title : row.name}
          {"artistName" in row && <small style={{display:"block",color:"var(--ink-secondary)"}}>{row.artistName}</small>}
        </span>
      </summary>
      {"notes" in row && <>
        {row.rating > 0 && <p>{"★".repeat(Math.min(5,row.rating))}</p>}
        {row.notes && <p>{row.notes}</p>}
        <p>{row.tags.join(" · ")}</p>
      </>}
      {"tracks" in row && <ol>{row.tracks.map(t => <li key={t.id}>{t.title}</li>)}</ol>}
      {"albumIds" in row && <><p>{row.summary}</p>{archive.albums.filter(a=>row.albumIds.includes(a.id)).map(a=><p key={a.id}>{a.title} · {a.artistName}</p>)}</>}
    </details>)}
    {rows.length > limit && <button className="btn-outline" onClick={()=>more(n=>n+40)}>Show more</button>}
  </main></div>;
}
