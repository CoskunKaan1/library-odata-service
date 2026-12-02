# Library OData Service (SAP Gateway & ABAP RFCs)

An SAP Gateway OData v2 backend service (`ZKC_LIBRARY_SRV` / `ZCL_ZKC_LIBRARY_SRV_DPC_EXT`) built with **SEGW** and backed by **15 custom RFC function modules** providing full CRUD, `$filter` queries, and transactional business validations for library Members, Books, and Loans.

## Architecture & Entities

The service exposes three Entity Sets, each mapped to dedicated RFC function groups and custom DDIC tables:

| Entity Set | Key | Supported `$filter` | Function Group | Custom Table |
| :--- | :--- | :--- | :--- | :--- |
| `/MemberSet` | `MemberId` | `Status` | `ZKC_FG_MEMBER` | `ZKC_T_MEMBER` |
| `/BookSet` | `BookId` | `Status` | `ZKC_FG_BOOK` | `ZKC_T_BOOK` |
| `/LoanSet` | `LoanId` | `MemberId`, `Status` | `ZKC_FG_LOAN` | `ZKC_T_LOAN` |

## Implemented Operations (15 RFCs + 15 DPC_EXT Methods)

- **MemberSet (`02_RFC_Member.abap`)**: `GET_LIST`, `GET`, `CREATE` (validates first/last name, auto-increments `MAX(member_id)+1`, default status `'A'`), `UPDATE`, `DELETE` (blocks deletion if the member has an active unreturned loan).
- **BookSet (`03_RFC_Book.abap`)**: `GET_LIST`, `GET`, `CREATE` (validates title/author/ISBN, auto-increments `MAX(book_id)+1`, default status `'A'`), `UPDATE`, `DELETE` (blocks deletion if book status is `'L'` loaned).
- **LoanSet (`04_RFC_Loan.abap`)**: `GET_LIST`, `GET`, `CREATE` (validates active member `'A'` & available book, sets loan status `'A'` & `sy-datum`, updates book status to `'L'`), `UPDATE` (processes return: sets loan status `'R'` & `return_date = sy-datum`, resets book status to `'A'`), `DELETE` (restores book status to `'A'` if deleting an active loan).
- **Error Handling (`DPC_EXT_TUMU_GUNCEL.abap`)**: Uses custom exception class `ZCX_KC_EXCEPTION` and propagates structured `BAPIRET2` messages through `mo_context->get_message_container( )` and `/IWBEP/CX_MGW_BUSI_EXCEPTION`.

## Repository Contents

| File | Description |
| :--- | :--- |
| `02_RFC_Member.abap` | 5 RFC function modules for `ZKC_FG_MEMBER` |
| `03_RFC_Book.abap` | 5 RFC function modules for `ZKC_FG_BOOK` |
| `04_RFC_Loan.abap` | 5 RFC function modules for `ZKC_FG_LOAN` |
| `DPC_EXT_TUMU_GUNCEL.abap` | All 15 redefined CRUD methods for `ZCL_ZKC_LIBRARY_SRV_DPC_EXT` |

## Setup & Testing in SAP

1. **DDIC (`SE11`)**: Create tables (`ZKC_T_MEMBER`, `ZKC_T_BOOK`, `ZKC_T_LOAN`), structures (`ZKC_S_*`), table types (`ZKC_TT_*`), and data elements (`ZKC_DE_*`).
2. **Exceptions (`SE24`)**: Create `ZCX_KC_EXCEPTION` with text IDs (`member_not_found`, `member_not_active`, `book_not_found`, `book_already_loaned`, `loan_not_found`, `loan_already_returned`, `db_error`).
3. **RFCs (`SE37`)**: Create function groups `ZKC_FG_MEMBER`, `ZKC_FG_BOOK`, `ZKC_FG_LOAN` and the 15 RFCs.
4. **OData (`SEGW` & `/IWFND/MAINT_SERVICE`)**: Define `MemberSet`, `BookSet`, `LoanSet`, generate runtime artifacts, implement the 15 methods in `ZCL_ZKC_LIBRARY_SRV_DPC_EXT`, register the service, and test CRUD requests in `/IWFND/GW_CLIENT`.

## Related Frontend Repository

- [`fiori-library-management-ui`](https://github.com/CoskunKaan1/fiori-library-management-ui) — SAPUI5 / Fiori frontend workspace for this service.
