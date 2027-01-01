with Ada.Calendar;
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Files.Types;

--  What the Details list's media columns show of a file: a picture's or
--  film's size in pixels, how long a sound or film is, and who plays it. Read
--  from the files themselves off the window's thread
--  (Files.Application.Media_Reader) and kept by the model
--  (Files.Model.Media_Details).
package Files.Media_Facts is

   --  Width and Height are 0, Milliseconds is 0 and Artist is empty where the
   --  file does not say.
   type Facts is record
      Width        : Natural := 0;
      Height       : Natural := 0;
      Milliseconds : Natural := 0;
      Artist       : Ada.Strings.Unbounded.Unbounded_String;
   end record;

   --  Whether files of this type have any such facts: pictures, sounds and
   --  films.
   --
   --  @param Filetype A filetype identifier (MIME type).
   --  @return True for an image/, audio/ or video/ type.
   function Is_Media (Filetype : String) return Boolean;

   --  A listed file to read: its path, its type and its time as listed, by
   --  which facts read before it changed are told apart.
   type Target is record
      Path     : Ada.Strings.Unbounded.Unbounded_String;
      Filetype : Ada.Strings.Unbounded.Unbounded_String;
      Listed   : Ada.Calendar.Time := Files.Types.Unknown_Time;
   end record;

   package Target_Vectors is new Ada.Containers.Vectors (Positive, Target);

   --  One file read.
   type Answer is record
      Path   : Ada.Strings.Unbounded.Unbounded_String;
      Listed : Ada.Calendar.Time := Files.Types.Unknown_Time;
      Found  : Facts;
   end record;

   package Answer_Vectors is new Ada.Containers.Vectors (Positive, Answer);

end Files.Media_Facts;
