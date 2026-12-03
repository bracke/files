with Files.Text_Encoding;

separate (Files.File_System.Search)
function Folded_Content_Matches
  (Bytes        : String;
   Folded_Query : String)
   return Boolean is
begin
   return Files.Text_Encoding.Text_Contains (Files.Text_Encoding.Searchable_Text (Bytes), Folded_Query);
end Folded_Content_Matches;
