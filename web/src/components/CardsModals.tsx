"use client";

import { ModalSheet } from "./ModalSheet";
import React, { useState } from "react";
import { Heart, Music2, Play, Plus } from "lucide-react";
import { discoveryDate, toDateInputValue, formatDuration, formatShortDate } from "@/lib/format";
import type { AlbumItem, ArtistItem, ShelfItem, SongItem } from "@/lib/types";
import {
  ArtistPortrait,
  CoverArtwork,
  DiscoveredStamp,
  DiscoveryField,
  InteractiveStars,
  SectionRuleHeader,
  TapeTag,
} from "./EditorialUI";

export function ArtistCardModal({
  artistName,
  moveButton,
  artistEntry,
  albums,
  songs,
  onClose,
  onOpenAlbum,
  onSaveNewArtist,
  onBrowseTag,
  onUpdateArtist,
  onPlay,
  onOpenInSpotify,
}: {
  artistName: string;
  moveButton: React.ReactNode;
  artistEntry?: ArtistItem;
  albums: AlbumItem[];
  songs: SongItem[];
  onClose: () => void;
  onOpenAlbum: (album: AlbumItem) => void;
  onSaveNewArtist: (name: string) => Promise<void>;
  onBrowseTag: (tag: string) => void;
  onUpdateArtist: (id: string, patch: Partial<ArtistItem>) => Promise<void>;
  onPlay: (title: string, artist: string, uri?: string | null) => void;
  onOpenInSpotify: (label: string, uri?: string | null) => void;
}) {
  const [date, setDate] = useState("");
  const [editing, setEditing] = useState(false);
  const [editNotes, setEditNotes] = useState(artistEntry?.notes ?? "");
  const [editTags, setEditTags] = useState<string[]>(artistEntry?.tags ?? []);
  const [newTag, setNewTag] = useState("");

  const matchingAlbums = albums.filter(
    (a) => a.artistName.toLowerCase() === artistName.toLowerCase()
  );
  const favTracks = [
    ...matchingAlbums.flatMap((a) =>
      a.tracks.filter((t) => t.isFavorite).map((t) => ({ title: t.title, uri: t.spotifyURI, duration: t.durationSeconds }))
    ),
    ...songs
      .filter((s) => s.artistName.toLowerCase() === artistName.toLowerCase() && s.isFavorite)
      .map((s) => ({ title: s.title, uri: s.spotifyURI, duration: s.durationSeconds })),
  ];

  return (
    <ModalSheet label={artistName} close={onClose}>
      <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
        <div className="sheet-grab" />
        <div className="sheet-scroll">
          <div
            style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: "15px", paddingTop: "12px" }}
          >
            <div className="small-caps-label">
              {artistEntry
                ? `ARTIST · ADDED ${formatShortDate(artistEntry.addedAt).toUpperCase()}`
                : "ARTIST"}
            </div>

            <ArtistPortrait
              name={artistName}
              imageURL={artistEntry?.imageURL}
              seed={artistEntry?.artworkSeed || artistName}
              size={92}
            />

            <h2 className="serif-title" style={{ textAlign: "center" }}>
              {artistName}
            </h2>
            {!editing && moveButton}
            {artistEntry ? (
              <>
                <InteractiveStars
                  rating={artistEntry.rating}
                  onChange={(next) => onUpdateArtist(artistEntry.id, { rating: next })}
                  size={18}
                  inkColor="var(--ink)"
                />

                <DiscoveredStamp date={artistEntry.discoveredAt} />
                {artistEntry.tags.length > 0 && (
                  <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", justifyContent: "center" }}>
                    {artistEntry.tags.map((tag) => (
                      <TapeTag key={tag} text={tag} onClick={() => onBrowseTag(tag)} />
                    ))}
                  </div>
                )}

                {artistEntry.notes && (
                  <div style={{ display: "flex", alignItems: "flex-start", gap: "6px", width: "100%" }}>
                    <span style={{ color: "var(--accent)", fontSize: "1.5rem", lineHeight: 0.9, fontFamily: "var(--font-serif), serif" }}>
                      ❝
                    </span>
                    <p className="serif-note" style={{ margin: 0 }}>
                      {artistEntry.notes}
                    </p>
                  </div>
                )}
              </>
            ) : (
              <button
                type="button"
                className="btn-outline"
                onClick={() => onSaveNewArtist(artistName)}
              >
                <Plus size={15} /> Save Artist to Crate
              </button>
            )}

            {matchingAlbums.length > 0 && (
              <div style={{ width: "100%", display: "flex", flexDirection: "column", gap: "10px" }}>
                <SectionRuleHeader title="In Your Crate" />
                <div style={{ display: "flex", gap: "12px", overflowX: "auto", paddingBottom: "4px" }}>
                  {matchingAlbums.map((album) => (
                    <button
                      key={album.id}
                      type="button"
                      className="btn-plain"
                      onClick={() => {
                        onClose();
                        onOpenAlbum(album);
                      }}
                      style={{ width: "92px", flexShrink: 0, textAlign: "left" }}
                    >
                      <CoverArtwork
                        title={album.title}
                        artist={album.artistName}
                        artworkURL={album.artworkURL}
                        seed={album.artworkSeed}
                        size={92}
                        radius={5}
                        shadow
                      />
                      <div
                        style={{
                          fontSize: "0.78rem",
                          fontWeight: 500,
                          marginTop: "5px",
                          whiteSpace: "nowrap",
                          overflow: "hidden",
                          textOverflow: "ellipsis",
                        }}
                      >
                        {album.title}
                      </div>
                    </button>
                  ))}
                </div>
              </div>
            )}

            {favTracks.length > 0 && (
              <div style={{ width: "100%", display: "flex", flexDirection: "column", gap: "6px" }}>
                <SectionRuleHeader title="Favorite Songs" />
                {favTracks.slice(0, 5).map((t, idx) => (
                  <div key={`${t.title}-${idx}`} className="track-row">
                    <span className="mono-label" style={{ fontSize: "0.72rem", color: "var(--ink-tertiary)" }}>
                      {String(idx + 1).padStart(2, "0")}
                    </span>
                    <span style={{ fontSize: "0.88rem", whiteSpace: "nowrap", overflow: "hidden", textOverflow: "ellipsis", maxWidth: "60%" }}>
                      <button className="btn-plain" onClick={() => onPlay(t.title, artistName, t.uri)}>{t.title}</button>
                    </span>
                    <span className="dotted-leader" />
                    <Heart size={12} fill="var(--accent)" stroke="var(--accent)" />
                    {t.duration > 0 && (
                      <span style={{ fontSize: "0.78rem", color: "var(--ink-secondary)" }}>
                        {formatDuration(t.duration)}
                      </span>
                    )}
                  </div>
                ))}
              </div>
            )}

            {editing && artistEntry && (
              <div style={{ width: "100%", display: "flex", flexDirection: "column", gap: "10px" }}>
                <SectionRuleHeader title="Edit Artist Note" />
                <DiscoveryField value={date} onChange={setDate} />
                <textarea
                  className="crate-textarea"
                  placeholder="Why you love this artist…"
                  value={editNotes}
                  onChange={(e) => setEditNotes(e.target.value)}
                />
                <div style={{ display: "flex", gap: "8px" }}>
                  <input
                    className="crate-input"
                    placeholder="Add tag"
                    value={newTag}
                    onChange={(e) => setNewTag(e.target.value)}
                  />
                  <button
                    type="button"
                    className="btn-outline"
                    onClick={() => {
                      const clean = newTag.trim().toLowerCase();
                      if (clean && !editTags.includes(clean)) setEditTags([...editTags, clean]);
                      setNewTag("");
                    }}
                  >
                    Add
                  </button>
                </div>
                {editTags.length > 0 && (
                  <div style={{ display: "flex", flexWrap: "wrap", gap: "6px" }}>
                    {editTags.map((t) => (
                      <TapeTag key={t} text={t} removable onClick={() => setEditTags(editTags.filter((x) => x !== t))} />
                    ))}
                  </div>
                )}
              </div>
            )}

            <div style={{ display: "flex", gap: "10px", width: "100%", marginTop: "4px" }}>
              <button
                type="button"
                className="btn-primary"
                style={{ flex: 1 }}
                onClick={() => onOpenInSpotify(artistName, artistEntry?.spotifyURI)}
              >
                <Music2 size={15} /> Open in Spotify
              </button>
              {artistEntry && (
                <button
                  type="button"
                  className="btn-outline"
                  style={{ flex: 1 }}
                  onClick={async () => {
                    if (editing) {
                      await onUpdateArtist(artistEntry.id, { notes: editNotes, tags: editTags, discoveredAt: discoveryDate(date) });
                      setEditing(false);
                    } else {
                      setEditNotes(artistEntry.notes);
                      setEditTags(artistEntry.tags);
                      setDate(toDateInputValue(artistEntry.discoveredAt));
                      setEditing(true);
                    }
                  }}
                >
                  {editing ? "Save" : "Edit"}
                </button>
              )}
            </div>
          </div>
        </div>
      </div>
    </ModalSheet>
  );
}

export function SongCardModal({
  song,
  moveButton,
  onClose,
  onBrowseTag,
  onUpdateSong,
  onDeleteSong,
  onPlay,
}: {
  song: SongItem;
  moveButton: React.ReactNode;
  onClose: () => void;
  onBrowseTag: (tag: string) => void;
  onUpdateSong: (id: string, patch: Partial<SongItem>) => Promise<void>;
  onDeleteSong: (id: string) => Promise<void>;
  onPlay: (title: string, artist: string, uri?: string | null) => void;
}) {
  const [date, setDate] = useState("");
  const [editing, setEditing] = useState(false);
  const [editNotes, setEditNotes] = useState(song.notes);
  const [editTags, setEditTags] = useState<string[]>(song.tags);
  const [newTag, setNewTag] = useState("");

  const subParts = [song.artistName];
  if (song.albumTitle) subParts.push(song.albumTitle);
  if (song.durationSeconds > 0) subParts.push(formatDuration(song.durationSeconds));

  return (
    <div className="sheet-backdrop" onClick={onClose}>
      <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
        <div className="sheet-grab" />
        <div
          className="sheet-scroll"
          style={{ display: "flex", flexDirection: "column", alignItems: "center", gap: "15px", paddingTop: "12px" }}
        >
          <div className="small-caps-label">
            SONG · ADDED {formatShortDate(song.addedAt).toUpperCase()}
          </div>

          <CoverArtwork
            title={song.title}
            artist={song.artistName}
            artworkURL={song.artworkURL}
            seed={song.artworkSeed}
            size={132}
            radius={6}
            shadow
          />

          <div style={{ textAlign: "center" }}>
            <h2 className="serif-title"><button className="btn-plain" onClick={() => onPlay(song.title, song.artistName, song.spotifyURI)}>{song.title}</button></h2>
            <div style={{ fontSize: "0.88rem", color: "var(--ink-secondary)", marginTop: "3px" }}>
              {subParts.join(" · ")}
            </div>
          </div>
          {!editing && moveButton}
          <div style={{ display: "flex", alignItems: "center", gap: "16px" }}>
            <InteractiveStars
              rating={song.rating}
              onChange={(next) => onUpdateSong(song.id, { rating: next })}
              size={19}
            />
            <button
              type="button"
              className="btn-plain"
              aria-label="Toggle favorite"
              onClick={() => onUpdateSong(song.id, { isFavorite: !song.isFavorite })}
            >
              <Heart
                size={21}
                fill={song.isFavorite ? "var(--accent)" : "none"}
                stroke={song.isFavorite ? "var(--accent)" : "var(--ink-tertiary)"}
              />
            </button>
          </div>

          {song.tags.length > 0 && (
            <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", justifyContent: "center" }}>
              {song.tags.map((t) => (
                <TapeTag key={t} text={t} onClick={() => onBrowseTag(t)} />
              ))}
            </div>
          )}

          <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", width: "100%", gap: "14px" }}>
            {song.notes ? (
              <div style={{ display: "flex", alignItems: "flex-start", gap: "6px", flex: 1 }}>
                <span style={{ color: "var(--accent)", fontSize: "1.5rem", lineHeight: 0.9, fontFamily: "var(--font-serif), serif" }}>
                  ❝
                </span>
                <p className="serif-note" style={{ margin: 0 }}>
                  {song.notes}
                </p>
              </div>
            ) : (
              <div style={{ flex: 1 }} />
            )}
            <DiscoveredStamp date={song.discoveredAt} />
          </div>

          {editing && (
            <div style={{ width: "100%", display: "flex", flexDirection: "column", gap: "10px" }}>
              <SectionRuleHeader title="Edit Note & Tags" />
              <DiscoveryField value={date} onChange={setDate} />
              <textarea
                className="crate-textarea"
                placeholder="Why I love this song…"
                value={editNotes}
                onChange={(e) => setEditNotes(e.target.value)}
              />
              <div style={{ display: "flex", gap: "8px" }}>
                <input
                  className="crate-input"
                  placeholder="Add tag"
                  value={newTag}
                  onChange={(e) => setNewTag(e.target.value)}
                />
                <button
                  type="button"
                  className="btn-outline"
                  onClick={() => {
                    const clean = newTag.trim().toLowerCase();
                    if (clean && !editTags.includes(clean)) setEditTags([...editTags, clean]);
                    setNewTag("");
                  }}
                >
                  Add
                </button>
              </div>
              {editTags.length > 0 && (
                <div style={{ display: "flex", flexWrap: "wrap", gap: "6px" }}>
                  {editTags.map((t) => (
                    <TapeTag key={t} text={t} removable onClick={() => setEditTags(editTags.filter((x) => x !== t))} />
                  ))}
                </div>
              )}
            </div>
          )}

          <div style={{ display: "flex", gap: "10px", width: "100%" }}>
            <button
              type="button"
              className="btn-primary"
              style={{ flex: 1 }}
              onClick={() => onPlay(song.title, song.artistName, song.spotifyURI)}
            >
              <Play size={14} fill="currentColor" /> Play on Spotify
            </button>
            <button
              type="button"
              className="btn-outline"
              style={{ flex: 1 }}
              onClick={async () => {
                if (editing) {
                  await onUpdateSong(song.id, { notes: editNotes, tags: editTags, discoveredAt: discoveryDate(date) });
                  setEditing(false);
                } else {
                  setEditNotes(song.notes);
                  setEditTags(song.tags);
                  setDate(toDateInputValue(song.discoveredAt));
                  setEditing(true);
                }
              }}
            >
              {editing ? "Save" : "Edit"}
            </button>
          </div>

          <button
            type="button"
            className="btn-plain"
            style={{ fontSize: "0.78rem", color: "var(--ink-tertiary)", marginTop: "4px" }}
            onClick={async () => {
              await onDeleteSong(song.id);
              onClose();
            }}
          >
            Remove song from Crate
          </button>
        </div>
      </div>
    </div>
  );
}

export function ShelfEditorModal({
  shelf,
  onClose,
  onSave,
}: {
  shelf: ShelfItem | null;
  onClose: () => void;
  onSave: (payload: { name: string; moodTag: string; summary: string }) => Promise<void>;
}) {
  const [name, setName] = useState(shelf?.name ?? "");
  const [moodTag, setMoodTag] = useState(shelf?.moodTag ?? "");
  const [summary, setSummary] = useState(shelf?.summary ?? "");

  return (
    <div className="sheet-backdrop" onClick={onClose}>
      <div className="sheet-panel" onClick={(e) => e.stopPropagation()}>
        <div className="sheet-grab" />
        <div style={{ padding: "8px 20px 12px", display: "flex", justifyContent: "space-between", alignItems: "center" }}>
          <button type="button" className="btn-plain" style={{ color: "var(--ink-secondary)" }} onClick={onClose}>
            Cancel
          </button>
          <h3 className="serif-headline">{shelf ? "Edit Shelf" : "New Shelf"}</h3>
          <button
            type="button"
            className="btn-plain"
            style={{ color: "var(--accent)", fontWeight: 600 }}
            disabled={!name.trim()}
            onClick={async () => {
              if (!name.trim()) return;
              await onSave({ name: name.trim(), moodTag: moodTag.trim(), summary: summary.trim() });
              onClose();
            }}
          >
            Save
          </button>
        </div>
        <div className="sheet-scroll" style={{ display: "flex", flexDirection: "column", gap: "12px" }}>
          <input
            className="crate-input"
            placeholder="Name (e.g. Late Night)"
            value={name}
            onChange={(e) => setName(e.target.value)}
            autoFocus
          />
          <input
            className="crate-input"
            placeholder="Mood label (optional, e.g. Midnight Mood)"
            value={moodTag}
            onChange={(e) => setMoodTag(e.target.value)}
          />
          <textarea
            className="crate-textarea"
            placeholder="Short note (optional)"
            value={summary}
            onChange={(e) => setSummary(e.target.value)}
          />
        </div>
      </div>
    </div>
  );
}
