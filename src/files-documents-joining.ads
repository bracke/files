with Files.Prompts;
with Files.Types;

--  Several PDFs made one, and one taken apart.
package Files.Documents.Joining is

   --  What became of it.
   --  @enum Joined The new document is there, or all of them are.
   --  @enum Unreadable The document named cannot be read, or asks for a password.
   --  @enum No_Such_Page The document ends before a page that was asked for.
   --  @enum Failed The new document could not be written.
   --  @enum Stopped It was given up.
   type Outcome is (Joined, Unreadable, No_Such_Page, Failed, Stopped);

   --  Write a new document of all the pages of Paths, in that order, with
   --  their outlines and forms. The documents stay as they are.
   --
   --  @param Paths The documents, two at least.
   --  @param Target The file to make.
   --  @param Work An empty folder for what is made on the way.
   --  @param Stop Asked between two documents whether to give up.
   --  @param Result What became of it.
   --  @param Problem The document that is Unreadable, else "".
   procedure Join
     (Paths   : Files.Types.String_Vectors.Vector;
      Target  : String;
      Work    : String;
      Stop    : not null access function return Boolean;
      Result  : out Outcome;
      Problem : out Files.Types.UString)
     with Pre => Natural (Paths.Length) >= 2;

   --  Write new documents of pages of the one at Path, which stays as it is:
   --  one of all the pages chosen, each once, or one for each part. They are
   --  named for the document and their pages, "report (1-3, 5).pdf".
   --
   --  @param Path The document.
   --  @param Choice The pages, and what is made of them.
   --  @param Folder The folder to make the documents in, an empty one.
   --  @param Stem What their names begin with.
   --  @param Stop Asked between two documents whether to give up.
   --  @param Made The names of the documents made.
   --  @param Result What became of it.
   procedure Take
     (Path   : String;
      Choice : Files.Prompts.Page_Choice;
      Folder : String;
      Stem   : String;
      Stop   : not null access function return Boolean;
      Made   : out Files.Types.String_Vectors.Vector;
      Result : out Outcome)
     with Pre => Files.Prompts."/=" (Choice.Kind, Files.Prompts.No_Pages);

end Files.Documents.Joining;
