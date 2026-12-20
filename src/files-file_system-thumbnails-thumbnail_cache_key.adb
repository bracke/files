separate (Files.File_System.Thumbnails)
function Thumbnail_Cache_Key
  (Source_Path : String)
   return String
is
   --  Which decoding the cached pixels came from. Raise it whenever a
   --  decoder comes to give different pixels for the same file (a photo
   --  turned as its orientation says, a fixed codec): the thumbnails made
   --  before are then not found again, and are pruned with the oldest.
   Decoder_Generation : constant String := "2";
begin
   return Files.File_System.Digests.SHA256_Hex
     (Decoder_Generation & ASCII.NUL & Source_Path & ASCII.NUL
      & Files.File_Identities.Token (Source_Path) & ASCII.NUL
      & Files.File_Identities.Revision (Source_Path));
end Thumbnail_Cache_Key;
