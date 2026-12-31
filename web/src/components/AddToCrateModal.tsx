"use client";

import React, { useLayoutEffect, useMemo, useRef, useState } from "react";
import { CheckCircle2, Circle, Plus, ChevronDown, X } from "lucide-react";
import {
  normalizeTags,
  type AddItemDraft,
  type AlbumItem,
  type ArtistItem,
  type CrateItemKind,
  type ShelfItem,
  type SongItem,
} from "@/lib/types";
import { discoveryDate } from "@/lib/format";
import { ArtistPortrait, CoverArtwork, DiscoveryField, InteractiveStars, TapeTag } from "./EditorialUI";

export function AddToCrateModal({
  draft,
  shelves,
  existingAlbums,
  existingArtists,
  existingSongs,
  allTags,
  onClose,
  onCreateShelf,
  onSaveAlbum,
  onSaveArtist,
  onSaveSong,
}: {
  draft: AddItemDraft;
  shelves: ShelfItem[];
  existingAlbums: AlbumItem[];
  existingArtists: ArtistItem[];
  existingSongs: SongItem[];
  allTags: string[];
  onClose: () => void;
  onCreateShelf: (name: string) => Promise<ShelfItem | null>;
  onSaveAlbum: (payload: {
    title: string;
    artistName: string;
    credits?: AddItemDraft["credits"];
    releaseYear: number;
    artworkURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string | null;
    onDeck: boolean;
    shelfIds: string[];
    tracks: AddItemDraft["tracks"];
  }) => Promise<void>;
  onSaveArtist: (payload: {
    name: string;
    imageURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string | null;
    onDeck: boolean;
  }) => Promise<void>;
  onSaveSong: (payload: {
    title: string;
    artistName: string;
    credits?: AddItemDraft["credits"];
    albumTitle: string;
    releaseYear: number;
    durationSeconds: number;
    artworkURL?: string | null;
    artworkSeed: string;
    spotifyID?: string | null;
    spotifyURI?: string | null;
    rating: number;
    notes: string;
    tags: string[];
    discoveredAt: string | null;
    onDeck: boolean;
  }) => Promise<void>;
}) {
  const [kind, setKind] = useState<CrateItemKind>(draft.initialKind);
  const [albumTitle, setAlbumTitle] = useState(draft.albumTitle);
  const [artistName, setArtistName] = useState(draft.artistName);
  const [songTitle, setSongTitle] = useState(draft.songTitle);
  const [yearText, setYearText] = useState(draft.releaseYear > 0 ? String(draft.releaseYear) : "");
  const [rating, setRating] = useState(0);
  const [notes, setNotes] = useState("");
  const [selectedTags, setSelectedTags] = useState<string[]>([]);
  const [selectedShelfIds, setSelectedShelfIds] = useState<string[]>([]);
  const [discoveredDate, setDiscoveredDate] = useState("");
  const [addingTag, setAddingTag] = useState(false);
  const [newTag, setNewTag] = useState("");
  const [addingShelf, setAddingShelf] = useState(false);
  const [newShelfName, setNewShelfName] = useState("");
  const [saving, setSaving] = useState(false);

  const [expanded, setExpanded] = useState(false);
  const [saveError, setSaveError] = useState(false);
  const dialog = useRef<HTMLDialogElement>(null);
  const scroll = useRef<HTMLDivElement>(null);
  const toggle = useRef<HTMLButtonElement>(null);

  useLayoutEffect(() => {
    const panel = dialog.current!;
    const top = window.scrollY;
    const body = document.body;
    const saved = { position: body.style.position, top: body.style.top, width: body.style.width };
    const root = document.documentElement;
    const overflow = root.style.overflow;
    root.style.overflow = "hidden";
    Object.assign(body.style, { position: "fixed", top: "-" + top + "px", width: "100%" });
    panel.showModal();
    return () => {
      panel.close();
      Object.assign(body.style, saved);
      root.style.overflow = overflow;
      window.scrollTo({ top, behavior: "instant" });
    };
  }, []);

  useLayoutEffect(() => {
    const area = scroll.current;
    if (!area || !toggle.current) return;
    area.scrollTop = expanded ? toggle.current.offsetTop - 10 : 0;
  }, [expanded]);
  const isManual = !draft.spotifyID && !draft.albumTitle && !draft.artistName && !draft.songTitle;

  const primaryTitle =
    kind === "album"
      ? albumTitle || songTitle
      : kind === "artist"
        ? artistName
        : songTitle || albumTitle;

  const canSave =
    kind === "artist"
      ? artistName.trim().length > 0
      : primaryTitle.trim().length > 0 && artistName.trim().length > 0;

  const suggestedTags = useMemo(() => {
    const defaults = ["late night", "road trip", "sunday morning", "winter", "walking"];
    return normalizeTags([...selectedTags, ...allTags, ...defaults]);
  }, [selectedTags, allTags]);

  const isAlreadySaved = useMemo(() => {
    if (kind === "album") {
      const sid = draft.spotifyAlbumID || draft.spotifyID;
      return existingAlbums.find(
        (a) =>
          (sid && a.spotifyID && sid === a.spotifyID) ||
          (a.title.toLowerCase() === primaryTitle.trim().toLowerCase() &&
            a.artistName.toLowerCase() === artistName.trim().toLowerCase())
      );
    }
    if (kind === "artist") {
      return existingArtists.find(
        (a) =>
          (draft.spotifyArtistID && a.spotifyID && draft.spotifyArtistID === a.spotifyID) ||
          a.name.toLowerCase() === artistName.trim().toLowerCase()
      );
    }
    return existingSongs.find(
      (s) =>
        (draft.spotifyID && s.spotifyID && draft.spotifyID === s.spotifyID) ||
        (s.title.toLowerCase() === primaryTitle.trim().toLowerCase() &&
          s.artistName.toLowerCase() === artistName.trim().toLowerCase())
    );
  }, [kind, draft, existingAlbums, existingArtists, existingSongs, primaryTitle, artistName]);

  const handleAddTag = () => {
    const clean = newTag.trim().toLowerCase();
    if (clean && !selectedTags.includes(clean)) {
      setSelectedTags([...selectedTags, clean]);
    }
    setNewTag("");
    setAddingTag(false);
  };

  const handleCreateShelf = async () => {
    const clean = newShelfName.trim();
    if (!clean) return;
    const created = await onCreateShelf(clean);
    if (created) {
      setSelectedShelfIds((prev) => [...prev, created.id]);
    }
    setNewShelfName("");
    setAddingShelf(false);
  };

  const handleSave = async (onDeck: boolean) => {
    if (!canSave || saving) return;
    setSaveError(false);
    setSaving(true);
    try {
      const isoDiscovered = discoveryDate(discoveredDate);
      const year = Number.parseInt(yearText, 10) || draft.releaseYear || 0;

      if (kind === "album") {
        const resolvedId = draft.spotifyAlbumID || draft.spotifyID || null;
        const resolvedUri = draft.spotifyAlbumID
          ? `spotify:album:${draft.spotifyAlbumID}`
          : draft.spotifyURI || null;
        await onSaveAlbum({
          title: primaryTitle,
          artistName,
          credits: artistName === draft.artistName ? draft.credits : undefined,
          releaseYear: year,
          artworkURL: draft.artworkURL,
          artworkSeed: draft.artworkSeed,
          spotifyID: resolvedId,
          spotifyURI: resolvedUri,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
          onDeck,
          shelfIds: selectedShelfIds,
          tracks: draft.tracks,
        });
      } else if (kind === "artist") {
        await onSaveArtist({
          name: artistName,
          imageURL: draft.artistImageURL ?? null,
          artworkSeed: draft.artworkSeed,
          spotifyID: draft.spotifyArtistID ?? null,
          spotifyURI: draft.spotifyArtistID ? `spotify:artist:${draft.spotifyArtistID}` : null,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
          onDeck,
        });
      } else {
        await onSaveSong({
          title: primaryTitle,
          artistName,
          credits: artistName === draft.artistName ? draft.credits : undefined,
          albumTitle,
          releaseYear: year,
          durationSeconds: draft.durationSeconds,
          artworkURL: draft.artworkURL,
          artworkSeed: draft.artworkSeed,
          spotifyID: draft.spotifyID,
          spotifyURI: draft.spotifyURI,
          rating,
          notes,
          tags: selectedTags,
          discoveredAt: isoDiscovered,
          onDeck,
        });
      }
      onClose();
    } catch {
      setSaveError(true);
    } finally {
      setSaving(false);
    }
  };

  return (
    <dialog ref={dialog} className="sheet-backdrop add-dialog" aria-labelledby="add-heading"
      onCancel={e => { e.preventDefault(); if (!saving) onClose(); }}
      onClick={e => { if (e.target === e.currentTarget && !saving) onClose(); }}>
      <div className="sheet-panel">
        <div className="sheet-grab" />
        <div className="add-heading">
          <span className="small-caps-label">{isManual ? "Manual entry" : kind}</span>
          <button type="button" className="btn-icon-circle" disabled={saving} onClick={onClose} aria-label="Close">
            <X size={17} />
          </button>
        </div>
        <div ref={scroll} className="sheet-scroll">
          {isManual ? (
            <>
              <h2 id="add-heading" className="serif-title">Add to Crate</h2>
          <div className="segmented" role="group" aria-label="Entry type">
            {(["album", "artist", "song"] as CrateItemKind[]).map((k) => (
              <button
                key={k} aria-pressed={kind === k}
                type="button"
                className={`segmented-btn ${kind === k ? "active" : ""}`}
                onClick={() => setKind(k)}
              >
                {k.charAt(0).toUpperCase() + k.slice(1)}
              </button>
            ))}
          </div>
            <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
              {kind === "album" && (
                <>
                  <input
                    className="crate-input"
                    placeholder="Album title"
                    value={albumTitle}
                    onChange={(e) => setAlbumTitle(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Artist"
                    value={artistName}
                    onChange={(e) => setArtistName(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Release year (optional)"
                    inputMode="numeric"
                    value={yearText}
                    onChange={(e) => setYearText(e.target.value)}
                  />
                </>
              )}
              {kind === "artist" && (
                <input
                  className="crate-input"
                  placeholder="Artist name"
                  value={artistName}
                  onChange={(e) => setArtistName(e.target.value)}
                />
              )}
              {kind === "song" && (
                <>
                  <input
                    className="crate-input"
                    placeholder="Song title"
                    value={songTitle}
                    onChange={(e) => setSongTitle(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Artist"
                    value={artistName}
                    onChange={(e) => setArtistName(e.target.value)}
                  />
                  <input
                    className="crate-input"
                    placeholder="Album (optional)"
                    value={albumTitle}
                    onChange={(e) => setAlbumTitle(e.target.value)}
                  />
                </>
              )}
            </div>
            </>
          ) : (
            <div className="add-preview">
              {kind === "artist" ? (
                <ArtistPortrait name={artistName} imageURL={draft.artistImageURL ?? draft.artworkURL} seed={draft.artworkSeed} size={168} />
              ) : (
                <CoverArtwork title={primaryTitle} artist={artistName} artworkURL={draft.artworkURL}
                  seed={draft.artworkSeed} size={168} radius={7} />
              )}
              <h2 id="add-heading">{primaryTitle}</h2>
              {kind !== "artist" && <span>{artistName}</span>}
              <p>Where would you like to keep this?</p>
            </div>
          )}
          {isAlreadySaved && (
            <div
              style={{
                background: "color-mix(in srgb, var(--tape) 48%, transparent)",
                padding: "9px 12px",
                borderRadius: "8px",
                fontSize: "0.78rem",
                color: "var(--ink-secondary)",
              }}
            >
              Already saved in {isAlreadySaved.onDeck ? "On Deck" : "Core"}. Adding again creates another copy.
            </div>
          )}
          <button ref={toggle} type="button" className="btn-plain add-toggle" aria-expanded={expanded}
            aria-controls="add-details" onClick={() => setExpanded(value => !value)}>
            {expanded ? "Hide details" : "Add more details"} <ChevronDown size={17}/>
          </button>
          <div id="add-details" hidden={!expanded}>
          <div style={{ display: "flex", flexDirection: "column", gap: "8px" }}>
            <span className="small-caps-label">Rating</span>
            <InteractiveStars rating={rating} onChange={setRating} size={24} />
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: "8px" }}>
            <span className="small-caps-label">Notes</span>
            <textarea
              className="crate-textarea"
              placeholder="Why I love it… (optional)"
              value={notes}
              onChange={(e) => setNotes(e.target.value)}
            />
          </div>

          <div style={{ display: "flex", flexDirection: "column", gap: "10px" }}>
            <span className="small-caps-label">Tags</span>
            <small>Use tags like “late night” to find albums, songs and artists together in Search. Shelves are collections of albums you curate.</small>
            <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", alignItems: "center" }}>
              {suggestedTags.map((tag) => {
                const active = selectedTags.includes(tag);
                return (
                  <TapeTag
                    key={tag}
                    text={tag}
                    selected={active}
                    onClick={() =>
                      setSelectedTags(
                        active ? selectedTags.filter((t) => t !== tag) : [...selectedTags, tag]
                      )
                    }
                  />
                );
              })}

              {addingTag ? (
                <div style={{ display: "inline-flex", gap: "6px", alignItems: "center" }}>
                  <input
                    className="crate-input"
                    style={{ width: "110px", padding: "5px 9px", fontSize: "0.78rem" }}
                    placeholder="tag"
                    value={newTag}
                    onChange={(e) => setNewTag(e.target.value)}
                    onKeyDown={(e) => e.key === "Enter" && handleAddTag()}
                    autoFocus
                  />
                  <button
                    type="button"
                    className="btn-plain"
                    style={{ fontSize: "0.78rem", color: "var(--accent)", fontWeight: 600 }}
                    onClick={handleAddTag}
                  >
                    Add
                  </button>
                </div>
              ) : (
                <button
                  type="button"
                  onClick={() => setAddingTag(true)}
                  style={{
                    display: "inline-flex",
                    alignItems: "center",
                    gap: "4px",
                    padding: "5px 11px",
                    borderRadius: "999px",
                    border: "1px dashed var(--rule)",
                    background: "transparent",
                    color: "var(--ink-secondary)",
                    fontSize: "0.78rem",
                    cursor: "pointer",
                  }}
                >
                  <Plus size={12} /> new tag
                </button>
              )}
            </div>
          </div>

          {kind === "album" && (
            <div style={{ display: "flex", flexDirection: "column", gap: "6px" }}>
              <span className="small-caps-label">Shelves</span>
              <div>
                {shelves.map((shelf) => {
                  const checked = selectedShelfIds.includes(shelf.id);
                  return (
                    <button
                      key={shelf.id}
                      type="button"
                      className="btn-plain"
                      onClick={() =>
                        setSelectedShelfIds(
                          checked
                            ? selectedShelfIds.filter((id) => id !== shelf.id)
                            : [...selectedShelfIds, shelf.id]
                        )
                      }
                      style={{
                        display: "flex",
                        alignItems: "center",
                        gap: "10px",
                        width: "100%",
                        padding: "10px 0",
                        borderBottom: "1px solid var(--rule)",
                        textAlign: "left",
                      }}
                    >
                      {checked ? (
                        <CheckCircle2 size={19} color="var(--accent)" />
                      ) : (
                        <Circle size={19} color="var(--ink-tertiary)" />
                      )}
                      <span style={{ fontSize: "0.92rem" }}>{shelf.name}</span>
                    </button>
                  );
                })}

                {addingShelf ? (
                  <div style={{ display: "flex", gap: "8px", paddingTop: "10px" }}>
                    <input
                      className="crate-input"
                      placeholder="Shelf name"
                      value={newShelfName}
                      onChange={(e) => setNewShelfName(e.target.value)}
                      onKeyDown={(e) => e.key === "Enter" && handleCreateShelf()}
                      autoFocus
                    />
                    <button
                      type="button"
                      className="btn-outline"
                      onClick={handleCreateShelf}
                    >
                      Create
                    </button>
                  </div>
                ) : (
                  <button
                    type="button"
                    className="btn-plain"
                    onClick={() => setAddingShelf(true)}
                    style={{
                      display: "flex",
                      alignItems: "center",
                      gap: "10px",
                      padding: "10px 0",
                      color: "var(--accent)",
                      fontSize: "0.9rem",
                      fontWeight: 500,
                    }}
                  >
                    <Plus size={18} /> New shelf
                  </button>
                )}
              </div>
            </div>
          )}

          <DiscoveryField value={discoveredDate} onChange={setDiscoveredDate} />
          </div>
        </div>
        <div className="add-footer">
          {saveError && <p role="alert">Couldn’t save. Please try again.</p>}
          <div className="library-choices">
            <button type="button" className="btn-primary" disabled={!canSave || saving}
              onClick={() => handleSave(false)}>Add to Core</button>
            <button type="button" className="btn-outline" disabled={!canSave || saving}
              onClick={() => handleSave(true)}>Add to On Deck</button>
          </div>
          <small role="status" style={{ display: "block", textAlign: "center", marginTop: 8, color: "var(--ink-secondary)" }}>
            {saving ? "Saving…" : "On Deck is for music you’re still getting to know."}
          </small>
        </div>
      </div>
    </dialog>
  );
}
