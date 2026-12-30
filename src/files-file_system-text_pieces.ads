--  A text file read from start to end with only a piece of it in memory: what
--  a content search looks through, and how a preview reaches a line far down.
package Files.File_System.Text_Pieces is

   --  Hand over a text file's text piece by piece, up to 1 GiB of it. A piece
   --  is whole lines, but for a line too long to be held: that goes in
   --  several, each beginning with the end of the one before.
   --
   --  @param Path The file; a link is not followed.
   --  @param Visit Takes a piece, UTF-8 whatever the file's encoding; False
   --    ends the reading.
   --  @param Is_Text False for a file that is empty or not text.
   --  @param Whole True when the file was read to its end, or is not text;
   --    False when it could not be read, or the reading ended before.
   procedure Read
     (Path    : String;
      Visit   : not null access function (Piece : String) return Boolean;
      Is_Text : out Boolean;
      Whole   : out Boolean);

end Files.File_System.Text_Pieces;
