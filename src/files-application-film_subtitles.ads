with Videolib.Players;
with Videolib.Tracks;

--  A film's subtitles: of a file beside it that has its name (film.srt,
--  film.de.srt), else of its own. Those in the user's language go first.
private package Files.Application.Film_Subtitles is

   --  @param Path The film.
   --  @param Tracks Its tracks.
   --  @return Whether it has any.
   function Has_Any (Path : String; Tracks : Videolib.Tracks.Track_Vectors.Vector) return Boolean;

   --  Have a film's subtitles drawn on its pictures.
   --
   --  @param Film The player it is open in.
   --  @param Path The film.
   procedure Show (Film : in out Videolib.Players.Player; Path : String);

end Files.Application.Film_Subtitles;
