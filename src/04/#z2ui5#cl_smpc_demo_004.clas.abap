" @keywords shopping cart app flexiblecolumnlayout navcontainer viewsettingsfilteritem viewsettingsitem viewsettingscustomitem verticallayout rangeslider messageitem link
" @summary The classic business process of finding and ordering products. - the UI5 demo app "Shopping Cart", rebuilt as one self-contained abap2UI5 class.
" @origin demo app Shopping Cart (sap.m/cart) - https://sdk.openui5.org/demoapps (status: generated - machine-written, not yet reviewed)
"! <p class="shorttext">demo app - Shopping Cart</p>
"!
"! The UI5 demo app Shopping Cart - the demo kit's showcase application -
"! rebuilt as ONE abap2UI5 class, page for page and control for control:
"! the category list with its live search, the product list per category
"! with its filter dialog, the welcome page, the product page, the product
"! comparison, the cart with its edit mode and save-for-later, the checkout
"! wizard with payment branch, addresses, delivery type and its summary,
"! and the order confirmation - with every MessageBox and MessageToast the
"! original shows. The original's FlexibleColumnLayout and its router are
"! kept: every route of its manifest.json is a call of route_to( ) here,
"! which puts the same pages into the same three columns, and the column
"! layouts its controllers set are set at the same moments.
"!
"! Where it differs from the original, and why - only what an app without a
"! browser-side model layer or a URL cannot do the same way:
"!
"!  - the OData V2 service and its mock server become ABAP data: the 123
"!    products, the 16 categories and the 13 featured products of the demo
"!    kit mock, verbatim. The search keeps the mock server's semantics (a
"!    case-sensitive substringof on the name), the category filter the
"!    original's Filter objects (OR inside a group, AND across groups).
"!  - there is no URL, so a route is a method call rather than a hash. The
"!    Back buttons (shown on small screens only, as there) walk the history
"!    of the routes taken instead of the browser's, and the NotFound target
"!    - reachable only through an unknown id typed into the URL - has
"!    nothing that could reach it and is not rebuilt.
"!  - the cart and the saved-for-later list stay in the BROWSER's local
"!    storage, exactly as the original's LocalStorageModel keeps them, under
"!    the same key (SHOPPING_CART). abap2UI5 ships both halves: the
"!    STORE_DATA frontend action writes - with a payload this class composes
"!    as JSON, because that action destructures its one argument and a
"!    `${ _bind( ) }` in it is resolved only for a VIEW-WIRED action, so the
"!    binding a handler passes arrives as text and the frontend deletes the
"!    key instead of writing it - and the invisible z2ui5.cc.Storage
"!    control reads the key back into its two-way bound `value`, so what it
"!    found is in s_storage-value by the time the `finished` event is
"!    handled - no JSON is parsed anywhere in this class. So a closed
"!    browser loses nothing here either - and the backend still sees the
"!    cart on every round-trip, which is where a price, a reservation or an
"!    order would be decided. Only a round-trip that CHANGED the cart writes
"!    (cart_refresh); startup and the restore mirror the tables into the
"!    bound structure without writing (cart_mirror), and the read wire
"!    carries check_queue_last. The comparison model's own local storage
"!    key (PRODUCT_COMPARISON) is not kept: every route that shows a
"!    comparison carries its two products, so the stored copy is never read.
"!  - the formatter module is business logic and moves to the backend: the
"!    price format, the status text and its ValueState, the cart total. The
"!    welcome tiles keep the original's CurrencyType binding, which formats
"!    in the browser's locale - a type, not a formatter.
"!  - the wizard's input checks run in ABAP. The original types every
"!    required input with a StringType (minLength, a `search` regex) or its
"!    EmailType, so a changed field turns red with the type's message, the
"!    message lands in the message model its footer's MessagePopover lists,
"!    and each step's change handler calls validateStep/invalidateStep. Here
"!    the same constraints are ABAP (input_error), decided on the same
"!    change events; the value states, the message list behind the same
"!    footer button and each step's bound `validated` follow from them. The
"!    regexes are the original's with \s spelled as a space and \w as
"!    [a-zA-Z0-9_], the one spelling ABAP POSIX and JavaScript read alike
"!    inside a bracket expression.
"!  - the original's _setDiscardableProperty compares a step with
"!    Wizard.getProgressStep( ), which no backend can read. The activate
"!    events of the steps behind the payment step and behind the invoice
"!    step set a flag instead (payment_passed, invoice_passed), and the
"!    Yes/No warnings ask on those.
"!  - the carousel's eight-second advance is the START_TIMER frontend
"!    event: its CAROUSEL_TICK event answers with the carousel's next( ) as
"!    a follow-up action and nothing else, so the tick re-renders nothing.
"!    A page change re-arms the timer from the view with no round-trip, and
"!    since START_TIMER holds one timer per app, that restarts the wait as
"!    onCarouselPageChanged does. Every round-trip cancels the pending timer,
"!    so every response re-arms it while the carousel is on screen - which
"!    also means any round-trip, not only a page change, restarts the
"!    eight seconds. The original's setTimeout keeps running on every page;
"!    this timer does not, because each of its ticks is a round-trip. Both
"!    armings pass START_TIMER's optional third argument `X`, so that
"!    round-trip keeps the busy overlay down - the original's client-side
"!    advance shows none either. abap2UI5 1.145.0 ignores the argument and
"!    raises the overlay on a slow tick as before. The random start page
"!    and the two promoted items are drawn in ABAP with cl_abap_random_int -
"!    once per app start, as there.
"!  - the i18n resource bundle becomes literals. The busy indicator the
"!    original shows until its OData metadata has loaded has nothing to wait
"!    for here, and the content density is abap2UI5's shell's to pick.
"!  - the style.css rules ride along in a core:HTML style block, because a
"!    port has no manifest to link a stylesheet from - scoped under the same
"!    `.sapUiDemoCart` class the App and the FlexibleColumnLayout carry.
"!
"! Original: src/sap.m/test/sap/m/demokit/cart in OpenUI5, archived under
"! ui5/demoapps/sap.m/cart.
"! Demo apps: https://sdk.openui5.org/demoapps
CLASS /z2ui5/cl_smpc_demo_004 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES ty_amount TYPE p LENGTH 13 DECIMALS 2.
    TYPES:
      BEGIN OF ty_s_category,
        category         TYPE string,
        categoryname     TYPE string,
        numberofproducts TYPE i,
      END OF ty_s_category.
    " one product as a list row or a welcome tile shows it
    TYPES:
      BEGIN OF ty_s_row,
        productid    TYPE string,
        category     TYPE string,
        name         TYPE string,
        suppliername TYPE string,
        price        TYPE ty_amount,
        price_text   TYPE string,
        currencycode TYPE string,
        pictureurl   TYPE string,
        status       TYPE string,
        status_text  TYPE string,
        status_state TYPE string,
        selected     TYPE abap_bool,
      END OF ty_s_row.
    TYPES ty_t_row TYPE STANDARD TABLE OF ty_s_row WITH DEFAULT KEY.
    " one product as the product page and a comparison panel show it
    TYPES:
      BEGIN OF ty_s_detail,
        productid        TYPE string,
        category         TYPE string,
        name             TYPE string,
        suppliername     TYPE string,
        shortdescription TYPE string,
        price_text       TYPE string,
        pictureurl       TYPE string,
        status_text      TYPE string,
        status_state     TYPE string,
        weight_text      TYPE string,
        measures_text    TYPE string,
      END OF ty_s_detail.
    " one cart entry - the fields the cart lists, the checkout and the
    " summary show, and what the browser's local storage keeps
    TYPES:
      BEGIN OF ty_s_entry,
        productid    TYPE string,
        category     TYPE string,
        name         TYPE string,
        pictureurl   TYPE string,
        price_text   TYPE string,
        currencycode TYPE string,
        quantity     TYPE i,
        status_text  TYPE string,
        status_state TYPE string,
      END OF ty_s_entry.
    TYPES ty_t_entry TYPE STANDARD TABLE OF ty_s_entry WITH DEFAULT KEY.
    TYPES:
      BEGIN OF ty_s_store,
        cart  TYPE ty_t_entry,
        saved TYPE ty_t_entry,
      END OF ty_s_store.
    TYPES:
      BEGIN OF ty_s_storage,
        type   TYPE string,
        prefix TYPE string,
        key    TYPE string,
        value  TYPE ty_s_store,
      END OF ty_s_storage.
    TYPES:
      BEGIN OF ty_s_supplier,
        suppliername TYPE string,
        selected     TYPE abap_bool,
      END OF ty_s_supplier.
    " one entry of the checkout's message model, as its MessagePopover lists it
    TYPES:
      BEGIN OF ty_s_message,
        type           TYPE string,
        message        TYPE string,
        additionaltext TYPE string,
      END OF ty_s_message.
    " one component per checked input, named like the field it checks: the
    " value state the original's StringType constraints put on a field when
    " it is changed, and the type's message. Enum-typed, so `None` and never
    " empty (model_init)
    TYPES:
      BEGIN OF ty_s_checks,
        cc_name       TYPE string,
        cc_number     TYPE string,
        cc_code       TYPE string,
        cc_expire     TYPE string,
        cod_firstname TYPE string,
        cod_lastname  TYPE string,
        cod_phone     TYPE string,
        cod_email     TYPE string,
        inv_address   TYPE string,
        inv_city      TYPE string,
        inv_zip       TYPE string,
        inv_country   TYPE string,
        del_address   TYPE string,
        del_city      TYPE string,
        del_zip       TYPE string,
        del_country   TYPE string,
      END OF ty_s_checks.

    " the app view model of the original (appView>): the FCL layout and the
    " smallScreenMode its stateChange handler keeps - true until the first
    " stateChange says otherwise, as there
    DATA layout            TYPE string.
    DATA small_screen      TYPE abap_bool VALUE abap_true.

    " Home
    DATA search_visible    TYPE abap_bool.
    DATA t_search          TYPE ty_t_row.
    TYPES temp1_a91376a05f TYPE STANDARD TABLE OF ty_s_category WITH DEFAULT KEY.
DATA t_categories      TYPE temp1_a91376a05f.

    " Category, and its filter dialog
    DATA category_name     TYPE string.
    DATA t_category        TYPE ty_t_row.
    TYPES temp2_a91376a05f TYPE STANDARD TABLE OF ty_s_supplier WITH DEFAULT KEY.
DATA t_suppliers       TYPE temp2_a91376a05f.
    DATA flt_available     TYPE abap_bool.
    DATA flt_out_of_stock  TYPE abap_bool.
    DATA flt_discontinued  TYPE abap_bool.
    DATA flt_low           TYPE i.
    DATA flt_high          TYPE i VALUE 5000.
    DATA flt_price_count   TYPE i.
    DATA info_visible      TYPE abap_bool.
    DATA info_text         TYPE string.

    " Welcome
    DATA t_promoted        TYPE ty_t_row.
    DATA t_viewed          TYPE ty_t_row.
    DATA t_favorite        TYPE ty_t_row.

    " Product - enum-typed status_state: the UI5 default until a product is
    " opened, an empty value is rejected outright
    DATA s_prod            TYPE ty_s_detail.

    " Comparison
    DATA s_cmp1            TYPE ty_s_detail.
    DATA s_cmp2            TYPE ty_s_detail.
    DATA cmp1_visible      TYPE abap_bool.
    DATA cmp2_visible      TYPE abap_bool.
    DATA cmp_placeholder   TYPE abap_bool.

    " Cart - the original's cfg> model is in_delete; the title follows it
    DATA t_cart            TYPE ty_t_entry.
    DATA t_saved           TYPE ty_t_entry.
    " what the original's LocalStorageModel is: the cart under its own key in
    " the browser's local storage. The whole structure is what STORE_DATA
    " writes, and `value` is what the z2ui5.cc.Storage control reads back
    DATA s_storage         TYPE ty_s_storage.
    DATA cart_total        TYPE string.
    DATA in_delete         TYPE abap_bool.
    " formatter.hasItems for the Edit button (either list) and for Proceed
    " (the cart)
    DATA cart_any          TYPE abap_bool.
    DATA cart_filled       TYPE abap_bool.
    DATA cart_title        TYPE string VALUE `Shopping Cart`.

    " Checkout - the original's one JSON model, one flat set of fields
    DATA pay_type          TYPE string.
    DATA cc_name           TYPE string.
    DATA cc_number         TYPE string.
    DATA cc_code           TYPE string.
    DATA cc_expire         TYPE string.
    DATA cod_firstname     TYPE string.
    DATA cod_lastname      TYPE string.
    DATA cod_phone         TYPE string.
    DATA cod_email         TYPE string.
    DATA inv_address       TYPE string.
    DATA inv_city          TYPE string.
    DATA inv_zip           TYPE string.
    DATA inv_country       TYPE string.
    DATA inv_note          TYPE string.
    DATA del_different     TYPE abap_bool.
    DATA del_address       TYPE string.
    DATA del_city          TYPE string.
    DATA del_zip           TYPE string.
    DATA del_country       TYPE string.
    DATA del_note          TYPE string.
    DATA del_type          TYPE string.
    DATA s_state           TYPE ty_s_checks.
    DATA s_state_text      TYPE ty_s_checks.
    " the four steps with inputs, validated="false" in the original until
    " their check passes - bound to each step's `validated`
    DATA cc_valid          TYPE abap_bool.
    DATA cod_valid         TYPE abap_bool.
    DATA inv_valid         TYPE abap_bool.
    DATA del_valid         TYPE abap_bool.
    " the message model: one entry per input that failed its type
    TYPES temp3_a91376a05f TYPE STANDARD TABLE OF ty_s_message WITH DEFAULT KEY.
DATA t_messages        TYPE temp3_a91376a05f.
    DATA msg_count         TYPE i.

  PROTECTED SECTION.
    TYPES:
      BEGIN OF ty_s_product,
        productid        TYPE string,
        name             TYPE string,
        category         TYPE string,
        suppliername     TYPE string,
        shortdescription TYPE string,
        pictureurl       TYPE string,
        price            TYPE string,
        currencycode     TYPE string,
        status           TYPE string,
        weight           TYPE string,
        weightunit       TYPE string,
        dimensionwidth   TYPE string,
        dimensiondepth   TYPE string,
        dimensionheight  TYPE string,
        dimensionunit    TYPE string,
      END OF ty_s_product.
    TYPES:
      BEGIN OF ty_s_featured,
        productid TYPE string,
        type      TYPE string,
      END OF ty_s_featured.
    " a route of the original's manifest.json with its arguments - what the
    " URL hash holds there
    TYPES:
      BEGIN OF ty_s_route,
        name     TYPE string,
        category TYPE string,
        product  TYPE string,
        item1    TYPE string,
        item2    TYPE string,
      END OF ty_s_route.

    " What the original's pictureUrl formatter resolves a mock path against.
    "
    " The mock rows carry the original's own spelling, `sap/ui/demo/mock/
    " images/HT-1000.jpg` (data_fidelity compares them against Products.json,
    " so they stay verbatim), and the original resolves it with
    " `sap.ui.require.toUrl( )` against a resource root the app DECLARES:
    " test/testsuite.qunit.js maps `sap/ui/demo/mock` to
    " `./../localService/mockdata`, and its formatter unit test asserts
    " exactly that. So the images are files of the demo app, not assets of
    " the UI5 runtime - `/resources/sap/ui/demo/mock/...`, which is what this
    " constant used to say, is a 404 and left every product without a
    " picture.
    "
    " A port has no app folder to serve them from, so the prefix is replaced
    " with the demo kit's deployed copy of that folder - the same
    " sdk.openui5.org/test-resources host the src/03 collection already uses
    " for sample images.
    CONSTANTS c_mock_prefix TYPE string VALUE `sap/ui/demo/mock/`.
    CONSTANTS c_base        TYPE string
      VALUE `https://sdk.openui5.org/test-resources/sap/m/demokit/cart/webapp/localService/mockdata/`.

    " the welcome carousel's four teaser images are files of the APP, not of
    " the mock: the original resolves `sap/ui/demo/cart/img/...` with
    " `sap.ui.require.toUrl( )` against its own webapp root. Same answer as
    " c_base, one folder up
    CONSTANTS c_img         TYPE string
      VALUE `https://sdk.openui5.org/test-resources/sap/m/demokit/cart/webapp/img/`.
    " Welcome.controller's _iCarouselLoopTime: the carousel moves on after
    " eight seconds - the START_TIMER delay, in milliseconds
    CONSTANTS c_carousel_ms TYPE string VALUE `8000`.

    DATA client          TYPE REF TO /z2ui5/if_client.
    TYPES temp4_a91376a05f TYPE STANDARD TABLE OF ty_s_product WITH DEFAULT KEY.
DATA t_all           TYPE temp4_a91376a05f.
    TYPES temp5_a91376a05f TYPE STANDARD TABLE OF ty_s_featured WITH DEFAULT KEY.
DATA t_featured      TYPE temp5_a91376a05f.
    " the route on show and the ones before it - what the browser history
    " holds there, walked by the Back buttons
    DATA s_route         TYPE ty_s_route.
    TYPES temp6_a91376a05f TYPE STANDARD TABLE OF ty_s_route WITH DEFAULT KEY.
DATA t_history       TYPE temp6_a91376a05f.
    " the page each NavContainer shows, re-issued after a rebuilt view
    DATA page_begin      TYPE string VALUE `page-home`.
    DATA page_mid        TYPE string VALUE `page-welcome`.
    DATA page_end        TYPE string VALUE `page-cart`.
    DATA page_wizard     TYPE string VALUE `wizardContentPage`.
    " the carousel page drawn at start (onInit's random setActivePage)
    DATA carousel_page   TYPE string.
    " the term of the last search - read by the search, bound by nothing
    DATA search_term     TYPE string.
    " the comparison model of the original: the category and the two items
    DATA cmp_category    TYPE string.
    DATA cmp_item1       TYPE string.
    DATA cmp_item2       TYPE string.
    " the slider values of the last confirmed filter - the original's
    " _iLowFilterPreviousValue / _iHighFilterPreviousValue
    DATA flt_low_prev    TYPE i.
    DATA flt_high_prev   TYPE i VALUE 5000.
    " the filter the list binding carries since the last confirm - it stays
    " when another category is opened, as a binding's filters do
    DATA flt_status      TYPE string_table.
    DATA flt_supplier    TYPE string_table.
    DATA flt_price       TYPE abap_bool.
    " the out-of-stock product waiting for the OK of its confirmation box
    DATA add_pending     TYPE string.
    " the cart entry waiting for the DELETE of its confirmation box
    DATA delete_pending  TYPE string.
    DATA delete_list     TYPE string.
    " the wizard's progress is past the payment step / the invoice step -
    " set by the activate events of every step behind it, cleared when that
    " progress is discarded. What getProgressStep( ) tells the original
    DATA payment_passed  TYPE abap_bool.
    DATA invoice_passed  TYPE abap_bool.
    " the values before the change a warning asks about: NO puts them back,
    " as the original's _oHistory
    DATA pay_type_prev   TYPE string.
    DATA del_prev        TYPE abap_bool.

    METHODS view_display.
    METHODS page_home
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_category
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_welcome
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_product
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_comparison
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_cart
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_checkout
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_summary
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS page_order_completed
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS dialogs
      IMPORTING
        parent TYPE REF TO /z2ui5/cl_ui5_view_builder.
    METHODS on_event.
    METHODS on_event_shop
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS on_event_cart
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS on_event_checkout
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS route_to
      IMPORTING
        name     TYPE string
        category TYPE string OPTIONAL
        product  TYPE string OPTIONAL
        item1    TYPE string OPTIONAL
        item2    TYPE string OPTIONAL.
    METHODS route_apply.
    METHODS set_layout
      IMPORTING
        columns TYPE string.
    METHODS nav_to
      IMPORTING
        nav  TYPE string
        page TYPE string.
    METHODS category_load
      IMPORTING
        category  TYPE string
        productid TYPE string OPTIONAL.
    METHODS filter_confirm.
    METHODS filter_match
      IMPORTING
        product       TYPE ty_s_product
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS category_rows
      IMPORTING
        category  TYPE string
        productid TYPE string OPTIONAL.
    METHODS product_show
      IMPORTING
        productid TYPE string.
    METHODS product_route
      IMPORTING
        productid TYPE string
        name      TYPE string DEFAULT `product`.
    METHODS category_of
      IMPORTING
        productid     TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS detail_of
      IMPORTING
        productid     TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_detail.
    METHODS comparison_show.
    METHODS cart_add
      IMPORTING
        productid TYPE string.
    METHODS cart_add_request
      IMPORTING
        productid TYPE string.
    METHODS cart_delete.
    METHODS cart_edit_toggle.
    METHODS cart_show_product
      IMPORTING
        productid TYPE string.
    METHODS search_refresh.
    METHODS cart_refresh.
    METHODS storage_json
      RETURNING
        VALUE(result) TYPE string.
    METHODS entries_json
      IMPORTING
        entries       TYPE ty_t_entry
      RETURNING
        VALUE(result) TYPE string.
    METHODS json_escape
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS cart_mirror.
    METHODS cart_restore.
    METHODS entry_of
      IMPORTING
        productid     TYPE string
      RETURNING
        VALUE(result) TYPE ty_s_entry.
    METHODS input_check
      IMPORTING
        field TYPE string.
    METHODS input_error
      IMPORTING
        field         TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS string_error
      IMPORTING
        val           TYPE string
        min           TYPE i
        max           TYPE i OPTIONAL
        regex         TYPE string OPTIONAL
      RETURNING
        VALUE(result) TYPE string.
    METHODS step_valid
      IMPORTING
        fields        TYPE string_table
      RETURNING
        VALUE(result) TYPE abap_bool.
    METHODS steps_check.
    METHODS messages_refresh.
    METHODS messages_clear.
    METHODS pay_type_apply.
    METHODS delivery_apply.
    METHODS wizard_branch.
    METHODS wizard_reset.
    METHODS wizard_to_step
      IMPORTING
        step TYPE string.
    METHODS row_of
      IMPORTING
        product       TYPE ty_s_product
      RETURNING
        VALUE(result) TYPE ty_s_row.
    METHODS status_text
      IMPORTING
        status        TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS status_state
      IMPORTING
        status        TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS price_text
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS picture_url
      IMPORTING
        val           TYPE string
      RETURNING
        VALUE(result) TYPE string.
    METHODS model_init.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_demo_004 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.
      DATA temp1 TYPE string_table.

    me->client = client.

    IF client->check_on_init( ) IS NOT INITIAL.
      model_init( ).
      view_display( ).
    ELSEIF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

    " Welcome.onCarouselPageChanged: the carousel's next( ) after eight
    " seconds, as a START_TIMER whose CAROUSEL_TICK comes back here. Every
    " round-trip cancels the pending timer, so every response re-arms it while
    " the carousel is on screen - the mid column's welcome page, not a phone,
    " where the original hides the carousel. `X`: nobody waits on the tick, so
    " it keeps the busy overlay down
    IF page_mid = `page-welcome` AND layout <> `OneColumn`
        AND client->get( )-s_device-system <> client->cs_device-system-phone.
      CLEAR temp1.
      INSERT `CAROUSEL_TICK` INTO TABLE temp1.
      INSERT c_carousel_ms INTO TABLE temp1.
      INSERT `X` INTO TABLE temp1.
      client->follow_up_action( val   = client->cs_event-start_timer
                                t_arg = temp1 ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    " the chain hangs off the factory( ), so `view` holds the mvc:View and the
    " statements below add INTO it (view-chain-layout)
    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp3 TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA temp4 TYPE string_table.
    DATA temp1 TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA fcl TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA nav_begin TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA nav_mid TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA nav_end TYPE REF TO /z2ui5/cl_ui5_view_builder.
      DATA temp6 TYPE string_table.
    view = /z2ui5/cl_ui5_view_builder=>factory(
        )->ele( n = `View` ns = `mvc`
            )->a( n = `displayBlock` v = `true`
            )->a( n = `height`       v = `100%`
            )->a( n = `xmlns`        v = `sap.m`
            )->a( n = `xmlns:mvc`    v = `sap.ui.core.mvc`
            )->a( n = `xmlns:f`      v = `sap.f`
            )->a( n = `xmlns:l`      v = `sap.ui.layout`
            )->a( n = `xmlns:form`   v = `sap.ui.layout.form`
            )->a( n = `xmlns:core`   v = `sap.ui.core`
            )->a( n = `xmlns:z2ui5`  v = `z2ui5.cc` ).

    " the read half of the original's LocalStorageModel: an invisible control
    " that reads the key and fires `finished` when what it finds differs from
    " the bound value. The write half is the STORE_DATA action in cart_refresh( )
    CLEAR temp3.
    temp3-check_queue_last = abap_true.
    view->tag( n = `Storage` ns = `z2ui5`
        )->a( n = `type`     v = client->_bind( s_storage-type )
        )->a( n = `prefix`   v = client->_bind( s_storage-prefix )
        )->a( n = `key`      v = client->_bind( s_storage-key )
        )->a( n = `value`    v = client->_bind( s_storage-value )
        )->a( n = `finished` v = client->_event( val    = `CART_LOADED`
                                                 " no arg: the value is BOUND, so it arrives in
                                                 " s_storage-value with this event and the handler
                                                 " reads it there (cart_restore). An event argument
                                                 " would hand the same payload over a second time,
                                                 " as JSON the app would then have to parse.
                                                 "
                                                 " the control reads and fires while the INITIAL view
                                                 " renders - i.e. while that very roundtrip still counts
                                                 " as in flight, which drops an ordinary wire's event
                                                 " (View1.eB busy guard) and with it the whole restore.
                                                 " check_queue_last keeps it and dispatches it once the
                                                 " response has landed
                                                 s_ctrl = temp3 ) ).

    dialogs( view ).

    " App.view.xml: the App and its FlexibleColumnLayout, both with the
    " sapUiDemoCart class the style.css rules are scoped under. stateChange
    " is BaseController.onStateChange - it keeps smallScreenMode and turns a
    " OneColumn layout back into two columns once there is room. The FCL
    " fires it while the initial view renders, which is why the wire queues
    " (check_queue_last), like the storage read above
    CLEAR temp4.
    INSERT `${$parameters>/maxColumnsCount}` INTO TABLE temp4.
    INSERT `${$parameters>/layout}` INTO TABLE temp4.
    CLEAR temp1.
    temp1-check_queue_last = abap_true.
    fcl = view->ele( `App`
        )->a( n = `id`    v = `app`
        )->a( n = `class` v = `sapUiDemoCart`

        )->ele( n = `FlexibleColumnLayout` ns = `f`
            )->a( n = `id`               v = `layout`
            )->a( n = `layout`           v = client->_bind( layout )
            )->a( n = `backgroundDesign` v = `Translucent`
            )->a( n = `class`            v = `sapUiDemoCart`
            )->a( n = `stateChange`      v = client->_event( val    = `STATE_CHANGE`
                                                             t_arg  = temp4
                                                             s_ctrl = temp1 ) ).

    " the router's targets, column by column (manifest.json): home, category,
    " checkout and ordercompleted go to the begin column, welcome, product
    " and comparison to the mid column, the cart to the end column
    nav_begin = fcl->ele( n = `beginColumnPages` ns = `f`
        )->ele( `NavContainer`
            )->a( n = `id` v = `nav-begin` ).
    page_home( nav_begin ).
    page_category( nav_begin ).
    page_checkout( nav_begin ).
    page_order_completed( nav_begin ).

    nav_mid = fcl->ele( n = `midColumnPages` ns = `f`
        )->ele( `NavContainer`
            )->a( n = `id` v = `nav-mid` ).
    page_welcome( nav_mid ).
    page_product( nav_mid ).
    page_comparison( nav_mid ).

    nav_end = fcl->ele( n = `endColumnPages` ns = `f`
        )->ele( `NavContainer`
            )->a( n = `id` v = `nav-end` ).
    page_cart( nav_end ).

    client->view_display( view->stringify( ) ).

    " a rebuilt NavContainer starts on its first page while the page a column
    " should show survives as class state - re-issue all of them
    nav_to( nav = `nav-begin`          page = page_begin ).
    nav_to( nav = `nav-mid`            page = page_mid ).
    nav_to( nav = `nav-end`            page = page_end ).
    nav_to( nav = `wizardNavContainer` page = page_wizard ).

    " the same for the wizard's branches: nextStep is an association no
    " binding can carry, and XMLView.create has just rebuilt the steps, so the
    " payment branch and the delivery-address branch are re-issued here or
    " they are gone after any redisplay (sample z2ui5_cl_smp_app_202, and the
    " linter's control-state-lost-on-rebuild)
    wizard_branch( ).

    " Welcome.controller.onInit: the carousel opens on a page drawn at random
    " (model_init draws it, so a rebuilt view opens on the same one)
    IF carousel_page IS NOT INITIAL.
      CLEAR temp6.
      INSERT `welcomeCarousel` INTO TABLE temp6.
      INSERT `setActivePage` INTO TABLE temp6.
      INSERT carousel_page INTO TABLE temp6.
      client->follow_up_action( val   = client->cs_event-control_by_id
                                t_arg = temp6 ).
    ENDIF.

  ENDMETHOD.


  METHOD dialogs.

    " the two popups the original creates in its controllers - the category
    " filter (CategoryFilterDialog.fragment.xml) and the checkout's
    " MessagePopover - held in the view's dependents and opened by id from a
    " view-wired control call, so opening either costs no round-trip
    DATA dependents TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp8 TYPE string_table.
    dependents = parent->ele( n = `dependents` ns = `mvc` ).

    " every selection of the dialog is two-way bound: the ViewSettingsItems'
    " `selected`, the RangeSlider's two values and the custom item's
    " filterCount. The dialog restores its items itself on cancel, so what
    " arrives with confirm, cancel and reset is what it shows
    CLEAR temp8.
    INSERT `${$parameters>/range}[0]` INTO TABLE temp8.
    INSERT `${$parameters>/range}[1]` INTO TABLE temp8.
    dependents->ele( `ViewSettingsDialog`
        )->a( n = `id`           v = `categoryFilterDialog`
        )->a( n = `confirm`      v = client->_event( `FILTER_CONFIRM` )
        )->a( n = `cancel`       v = client->_event( `FILTER_CANCEL` )
        )->a( n = `resetFilters` v = client->_event( `FILTER_RESET` )

        )->ele( `filterItems`
            )->ele( `ViewSettingsFilterItem`
                )->a( n = `text` v = `Availability`
                )->a( n = `key`  v = `availabilityKey`

                )->ele( `items`
                    )->tag( `ViewSettingsItem`
                        )->a( n = `text`     v = `Available`
                        )->a( n = `key`      v = `Available`
                        )->a( n = `selected` v = client->_bind( flt_available )
                    )->tag( `ViewSettingsItem`
                        )->a( n = `text`     v = `Out of Stock`
                        )->a( n = `key`      v = `OutOfStock`
                        )->a( n = `selected` v = client->_bind( flt_out_of_stock )
                    )->tag( `ViewSettingsItem`
                        )->a( n = `text`     v = `Discontinued`
                        )->a( n = `key`      v = `Discontinued`
                        )->a( n = `selected` v = client->_bind( flt_discontinued )

                )->end(
            )->end(
            )->ele( `ViewSettingsCustomItem`
                )->a( n = `text`        v = `Price`
                )->a( n = `key`         v = `Price`
                )->a( n = `filterCount` v = client->_bind( flt_price_count )

                )->ele( `customControl`
                    )->ele( n = `VerticalLayout` ns = `l`
                        )->a( n = `width` v = `100%`
                        )->a( n = `class` v = `sapUiContentPadding`

                        )->tag( `RangeSlider`
                            )->a( n = `id`     v = `rangeSlider`
                            )->a( n = `width`  v = `100%`
                            )->a( n = `value`  v = client->_bind( flt_low )
                            )->a( n = `value2` v = client->_bind( flt_high )
                            )->a( n = `class`  v = `sapUiSmallMarginTop`
                            )->a( n = `max`    v = `5000`
                            )->a( n = `step`   v = `10`
                            )->a( n = `change` v = client->_event( val   = `FILTER_CHANGE`
                                                                   t_arg = temp8 )

                    )->end(
                )->end(
            )->end(
            )->ele( `ViewSettingsFilterItem`
                )->a( n = `text`  v = `Supplier`
                )->a( n = `key`   v = `supplierKey`
                )->a( n = `items` v = client->_bind( t_suppliers )

                )->ele( `items`
                    )->tag( `ViewSettingsItem`
                        )->a( n = `text`     v = `{SUPPLIERNAME}`
                        )->a( n = `key`      v = `{SUPPLIERNAME}`
                        )->a( n = `selected` v = `{SELECTED}` ).

    " Checkout.controller.onShowMessagePopoverPress: the message model's
    " entries, each with the original's "Show more information" link
    dependents->ele( `MessagePopover`
        )->a( n = `id`    v = `messagePopover`
        )->a( n = `items` v = client->_bind( t_messages )

        )->ele( `items`
            )->ele( `MessageItem`
                )->a( n = `type`     v = `{TYPE}`
                )->a( n = `title`    v = `{MESSAGE}`
                )->a( n = `subtitle` v = `{ADDITIONALTEXT}`

                )->ele( `link`
                    )->tag( `Link`
                        )->a( n = `text`   v = `Show more information`
                        )->a( n = `href`   v = `http://sap.com`
                        )->a( n = `target` v = `_blank` ).

  ENDMETHOD.


  METHOD page_home.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp10 TYPE /z2ui5/if_client=>ty_s_event_control.
    DATA content TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `page-home`
        )->a( n = `title`            v = `Product Catalog`
        )->a( n = `backgroundDesign` v = `Solid` ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`       v = `Region`
            )->a( n = `rootLabel`      v = `Product Catalog Search and Navigation`
            )->a( n = `subHeaderRole`  v = `Search`
            )->a( n = `subHeaderLabel` v = `Products`
            )->a( n = `contentRole`    v = `Navigation`
            )->a( n = `contentLabel`   v = `List Of Categories`
            )->a( n = `headerRole`     v = `Region`
            )->a( n = `headerLabel`    v = `Home Header` ).

    page->ele( `headerContent`
        )->tag( `Button`
            )->a( n = `icon`    v = `sap-icon://home`
            )->a( n = `press`   v = client->_event( `HOME` )
            )->a( n = `visible` v = client->_bind( small_screen ) ).

    " the search runs on every keystroke (liveChange), as the original's
    " does. The text travels as the event's argument and the field's value is
    " NOT bound: a bound value would come back with every response and
    " overwrite what was typed while the round-trip was on its way. The queue
    " keeps the last keystroke when they come faster than the round-trips
    CLEAR temp10.
    temp10-check_queue_last = abap_true.
    temp10-check_no_busy = abap_true.
    page->ele( `subHeader`
        )->ele( `Toolbar`
            )->a( n = `id` v = `searchBar33343`

            )->tag( `SearchField`
                )->a( n = `id`          v = `searchField`
                )->a( n = `liveChange`  v = client->_event( val    = `SEARCH`
                                                            arg    = `${$parameters>/newValue}`
                                                            s_ctrl = temp10 )
                )->a( n = `placeholder` v = `Search`
                )->a( n = `tooltip`     v = `Search`
                )->a( n = `width`       v = `100%` ).

    content = page->ele( `content` ).

    content->tag( `PullToRefresh`
        )->a( n = `id`      v = `pullToRefresh`
        )->a( n = `visible` v = `{device>/support/touch}`
        )->a( n = `refresh` v = client->_event( `SEARCH_REFRESH` ) ).

    " the search results. On a desktop the list is SingleSelectMaster and a
    " click SELECTS the row - ListItemBase.ontap takes the
    " isIncludedIntoSelection( ) branch and never fires the item's press - so
    " the navigation hangs off the list's selectionChange; on a phone the
    " list has no mode and the item's press carries it, as there
    content->ele( `List`
        )->a( n = `id`                 v = `productList`
        )->a( n = `visible`            v = client->_bind( search_visible )
        )->a( n = `mode`               v = `{= ${device>/system/phone} ? 'None' : 'SingleSelectMaster'}`
        )->a( n = `selectionChange`    v = client->_event( val = `PRODUCT_SELECT`
                                                           arg = `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` )
        )->a( n = `noDataText`         v = `No products found`
        )->a( n = `busyIndicatorDelay` v = `0`
        )->a( n = `items`              v = client->_bind( t_search )

        )->ele( `items`
            )->ele( `ObjectListItem`
                )->a( n = `type`             v = `{= ${device>/system/phone} ? 'Active' : 'Inactive'}`
                )->a( n = `icon`             v = `{PICTUREURL}`
                )->a( n = `title`            v = `{NAME}`
                )->a( n = `number`           v = `{PRICE_TEXT}`
                )->a( n = `numberUnit`       v = `EUR`
                )->a( n = `press`            v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                )->a( n = `iconDensityAware` b = abap_false

                )->ele( `attributes`
                    )->tag( `ObjectAttribute`
                        )->a( n = `text` v = `{SUPPLIERNAME}`

                )->end(
                )->ele( `firstStatus`
                    )->tag( `ObjectStatus`
                        )->a( n = `text`  v = `{STATUS_TEXT}`
                        )->a( n = `state` v = `{STATUS_STATE}` ).

    content->ele( `List`
        )->a( n = `id`                 v = `categoryList`
        )->a( n = `headerText`         v = `Categories`
        " _search( ) shows ONE of the two lists: the categories give way to the
        " search results and come back when the field is cleared
        )->a( n = `visible`            v = |\{= !${ client->_bind( search_visible ) } \}|
        )->a( n = `mode`               v = `None`
        )->a( n = `busyIndicatorDelay` v = `0`
        )->a( n = `items`              v = client->_bind( t_categories )

        )->ele( `items`
            )->tag( `StandardListItem`
                )->a( n = `title`   v = `{CATEGORYNAME}`
                )->a( n = `type`    v = `Active`
                )->a( n = `counter` v = `{NUMBEROFPRODUCTS}`
                )->a( n = `press`   v = client->_event( val = `CATEGORY` arg = `${CATEGORY}` )
                )->a( n = `tooltip` v = `Open category {CATEGORYNAME}` ).

  ENDMETHOD.


  METHOD page_category.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp11 TYPE string_table.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `page-category`
        )->a( n = `title`            v = client->_bind( category_name )
        )->a( n = `backgroundDesign` v = `Solid`
        )->a( n = `showNavButton`    b = abap_true
        )->a( n = `navButtonPress`   v = client->_event( `BACK_CATEGORIES` ) ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Category`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = |{ client->_bind( category_name ) } Items of Category|
            )->a( n = `footerRole`   v = `Region`
            )->a( n = `footerLabel`  v = `Filter`
            )->a( n = `headerRole`   v = `Region`
            )->a( n = `headerLabel`  v = `Category Header` ).

    CLEAR temp11.
    INSERT `categoryFilterDialog` INTO TABLE temp11.
    INSERT `open` INTO TABLE temp11.
    page->ele( `headerContent`
        )->tag( `Button`
            )->a( n = `id`    v = `masterListFilterButton`
            )->a( n = `icon`  v = `sap-icon://filter`
            )->a( n = `press` v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                            t_arg = temp11 ) ).

    " the product list of the category. `selected` is bound, so the product
    " a product route opens is the selected row, as fnDataReceived selects it
    page->ele( `content`
        )->ele( `List`
            )->a( n = `id`                 v = `categoryProductList`
            )->a( n = `mode`               v = `{= ${device>/system/phone} ? 'None' : 'SingleSelectMaster'}`
            )->a( n = `selectionChange`    v = client->_event( val = `CATEGORY_PRODUCT`
                                                               arg = `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` )
            )->a( n = `noDataText`         v = `No products found`
            )->a( n = `busyIndicatorDelay` v = `0`
            )->a( n = `items`              v = client->_bind( t_category )

            )->ele( `infoToolbar`
                )->ele( `Toolbar`
                    )->a( n = `id`      v = `categoryInfoToolbar`
                    )->a( n = `visible` v = client->_bind( info_visible )

                    )->ele( `content`
                        )->tag( `Title`
                            )->a( n = `id`   v = `categoryInfoToolbarTitle`
                            )->a( n = `text` v = client->_bind( info_text )

                    )->end(
                )->end(
            )->end(
            )->ele( `items`
                )->ele( `ObjectListItem`
                    )->a( n = `type`             v = `{= ${device>/system/phone} ? 'Active' : 'Inactive'}`
                    )->a( n = `icon`             v = `{PICTUREURL}`
                    )->a( n = `title`            v = `{NAME}`
                    )->a( n = `number`           v = `{PRICE_TEXT}`
                    )->a( n = `numberUnit`       v = `{CURRENCYCODE}`
                    )->a( n = `press`            v = client->_event( val = `CATEGORY_PRODUCT` arg = `${PRODUCTID}` )
                    )->a( n = `iconDensityAware` b = abap_false
                    )->a( n = `tooltip`          v = `Open details for {NAME}`
                    )->a( n = `selected`         v = `{SELECTED}`

                    )->ele( `attributes`
                        )->tag( `ObjectAttribute`
                            )->a( n = `visible` b = abap_true
                            )->a( n = `text`    v = `{SUPPLIERNAME}`
                        )->tag( `ObjectAttribute`
                            )->a( n = `visible` v = `{device>/system/desktop}`
                            )->a( n = `active`  b = abap_true
                            )->a( n = `text`    v = `Compare`
                            )->a( n = `press`   v = client->_event( val = `COMPARE` arg = `${PRODUCTID}` )

                    )->end(
                    )->ele( `firstStatus`
                        )->tag( `ObjectStatus`
                            )->a( n = `text`  v = `{STATUS_TEXT}`
                            )->a( n = `state` v = `{STATUS_STATE}` ).

  ENDMETHOD.


  METHOD page_product.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA content TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `page-product`
        )->a( n = `backgroundDesign` v = `Solid` ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Product Details`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Product Description`
            )->a( n = `headerRole`   v = `Region`
            )->a( n = `headerLabel`  v = `Product Header`
            )->a( n = `footerRole`   v = `Region`
            )->a( n = `footerLabel`  v = `Product Footer` ).

    page->ele( `customHeader`
        )->ele( `Bar`
            )->ele( `contentLeft`
                )->tag( `Button`
                    )->a( n = `type`    v = `Back`
                    )->a( n = `visible` v = client->_bind( small_screen )
                    )->a( n = `press`   v = client->_event( `BACK` )

            )->end(
            )->ele( `contentMiddle`
                )->tag( `Title`
                    )->a( n = `level` v = `H2`
                    )->a( n = `text`  v = client->_bind( s_prod-name )

            )->end(
            )->ele( `contentRight`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://customer`
                    )->a( n = `press`   v = client->_event( `AVATAR` )
                    )->a( n = `tooltip` v = `Login`
                )->tag( `ToggleButton`
                    )->a( n = `icon`    v = `sap-icon://cart`
                    " what the original binds: `{= ${layout}.startsWith('ThreeColumns') }`.
                    " Derived from the bound layout rather than from a flag of its
                    " own, so the button on the OTHER page follows too - and an
                    " expression binding cannot be written back, which a two-way
                    " bound `pressed` would be, inverting TOGGLE_CART twice
                    )->a( n = `pressed` v = |\{= ${ client->_bind( layout ) }.startsWith('ThreeColumns') \}|
                    )->a( n = `tooltip` v = `Show Shopping Cart`
                    )->a( n = `press`   v = client->_event( val = `TOGGLE_CART` arg = `product` ) ).

    page->ele( `footer`
        )->ele( `Toolbar`
            )->tag( `ToolbarSpacer`
            )->tag( `Button`
                )->a( n = `text`  v = `Add to Cart`
                )->a( n = `type`  v = `Emphasized`
                )->a( n = `press` v = client->_event( `ADD_TO_CART` ) ).

    content = page->ele( `content` ).

    content->ele( `ObjectHeader`
        )->a( n = `title`      v = client->_bind( s_prod-name )
        )->a( n = `titleLevel` v = `H3`
        )->a( n = `number`     v = client->_bind( s_prod-price_text )
        )->a( n = `numberUnit` v = `EUR`

        )->ele( `attributes`
            )->tag( `ObjectAttribute`
                )->a( n = `title` v = `Supplier`
                )->a( n = `text`  v = client->_bind( s_prod-suppliername )
            )->tag( `ObjectAttribute`
                )->a( n = `title` v = `Description`
                )->a( n = `text`  v = client->_bind( s_prod-shortdescription )
            )->tag( `ObjectAttribute`
                )->a( n = `title` v = `Weight`
                )->a( n = `text`  v = client->_bind( s_prod-weight_text )
            )->tag( `ObjectAttribute`
                )->a( n = `title` v = `Measures`
                )->a( n = `text`  v = client->_bind( s_prod-measures_text )

        )->end(
        )->ele( `statuses`
            )->tag( `ObjectStatus`
                )->a( n = `text`  v = client->_bind( s_prod-status_text )
                )->a( n = `state` v = client->_bind( s_prod-status_state ) ).

    " the picture opens full size in the LightBox of its detailBox - the
    " Image does that itself on press, no round-trip
    content->ele( `VBox`
        )->a( n = `alignItems` v = `Center`
        )->a( n = `renderType` v = `Div`

        )->ele( `Image`
            )->a( n = `id`           v = `productImage`
            )->a( n = `src`          v = client->_bind( s_prod-pictureurl )
            )->a( n = `decorative`   b = abap_true
            )->a( n = `densityAware` b = abap_false
            )->a( n = `class`        v = `sapUiSmallMargin`
            )->a( n = `width`        v = `100%`
            )->a( n = `height`       v = `100%`

            )->ele( `detailBox`
                )->ele( `LightBox`
                    )->a( n = `id` v = `lightBox`

                    )->ele( `imageContent`
                        )->tag( `LightBoxItem`
                            )->a( n = `imageSrc` v = client->_bind( s_prod-pictureurl )
                            )->a( n = `title`    v = client->_bind( s_prod-name ) ).

  ENDMETHOD.


  METHOD page_comparison.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA box TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `page-comparison`
        )->a( n = `backgroundDesign` v = `Solid` ).

    page->ele( `customHeader`
        )->ele( `Bar`
            )->ele( `contentMiddle`
                )->tag( `Title`
                    )->a( n = `level` v = `H2`
                    )->a( n = `text`  v = `Product Comparison`

            )->end(
            )->ele( `contentRight`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://customer`
                    )->a( n = `press`   v = client->_event( `AVATAR` )
                    )->a( n = `tooltip` v = `Login`
                )->tag( `ToggleButton`
                    )->a( n = `icon`    v = `sap-icon://cart`
                    )->a( n = `pressed` v = |\{= ${ client->_bind( layout ) }.startsWith('ThreeColumns') \}|
                    )->a( n = `tooltip` v = `Show Shopping Cart`
                    )->a( n = `press`   v = client->_event( val = `TOGGLE_CART` arg = `comparison` ) ).

    " the two ComparisonItem fragments, written out once each: the panel of
    " a product the route does not carry is hidden, and the placeholder with
    " the how-to shows instead (_onRoutePatternMatched's updatePanel)
    box = page->ele( `content`
        )->ele( `ScrollContainer`
            )->a( n = `height`     v = `100%`
            )->a( n = `width`      v = `100%`
            )->a( n = `horizontal` b = abap_false
            )->a( n = `vertical`   b = abap_true
            )->a( n = `focusable`  b = abap_false

            )->ele( `HBox`
                )->a( n = `class` v = `comparebox`
                )->a( n = `id`    v = `comparisonContainer` ).

    box->ele( `Panel`
        )->a( n = `height`  v = `100%`
        )->a( n = `visible` v = client->_bind( cmp1_visible )

        )->ele( `headerToolbar`
            )->ele( `Toolbar`
                )->tag( `Text`
                    )->a( n = `text` v = |{ client->_bind( s_cmp1-name ) } - { client->_bind( s_cmp1-productid ) }|
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://sys-cancel`
                    )->a( n = `press`   v = client->_event( val = `CMP_REMOVE` arg = `1` )
                    )->a( n = `tooltip` v = `Remove Product from Comparison`

            )->end(
        )->end(
        )->ele( `HBox`
            )->a( n = `class` v = `comparebox`

            )->ele( `VBox`
                )->ele( `Image`
                    )->a( n = `src`          v = client->_bind( s_cmp1-pictureurl )
                    )->a( n = `alt`          v = `Enlarge picture of product`
                    )->a( n = `densityAware` b = abap_false
                    )->a( n = `class`        v = `sapUiSmallMarginTop`
                    )->a( n = `width`        v = `100%`
                    )->a( n = `height`       v = `100%`

                    )->ele( `detailBox`
                        )->ele( `LightBox`
                            )->ele( `imageContent`
                                )->tag( `LightBoxItem`
                                    )->a( n = `imageSrc` v = client->_bind( s_cmp1-pictureurl )
                                    )->a( n = `title`    v = client->_bind( s_cmp1-name )

                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(
            )->ele( `VBox`
                )->a( n = `alignItems` v = `End`

                )->tag( `ObjectListItem`
                    )->a( n = `class`      v = `productPrice welcomePrice`
                    )->a( n = `number`     v = client->_bind( s_cmp1-price_text )
                    )->a( n = `numberUnit` v = `EUR`
                )->tag( `ObjectStatus`
                    )->a( n = `class` v = `sapUiSmallMarginBottom`
                    )->a( n = `text`  v = client->_bind( s_cmp1-status_text )
                    )->a( n = `state` v = client->_bind( s_cmp1-status_state )
                )->tag( `Button`
                    )->a( n = `text`  v = `Add to Cart`
                    )->a( n = `type`  v = `Emphasized`
                    )->a( n = `press` v = client->_event( val = `CMP_ADD_TO_CART` arg = `1` )

            )->end(
        )->end(
        )->ele( n = `Form` ns = `form`
            )->a( n = `editable` b = abap_false

            )->ele( n = `layout` ns = `form`
                )->tag( n = `ResponsiveGridLayout` ns = `form`
                    )->a( n = `labelSpanXL`             v = `12`
                    )->a( n = `labelSpanL`              v = `12`
                    )->a( n = `labelSpanM`              v = `12`
                    )->a( n = `labelSpanS`              v = `12`
                    )->a( n = `adjustLabelSpan`         b = abap_false
                    )->a( n = `emptySpanXL`             v = `4`
                    )->a( n = `emptySpanL`              v = `4`
                    )->a( n = `emptySpanM`              v = `4`
                    )->a( n = `emptySpanS`              v = `0`
                    )->a( n = `singleContainerFullSize` b = abap_false

            )->end(
            )->ele( n = `formContainers` ns = `form`
                )->ele( n = `FormContainer` ns = `form`
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Supplier`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp1-suppliername )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Description`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp1-shortdescription )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Weight`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp1-weight_text )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Measures`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp1-measures_text ) ).

    box->ele( `Panel`
        )->a( n = `height`  v = `100%`
        )->a( n = `visible` v = client->_bind( cmp2_visible )

        )->ele( `headerToolbar`
            )->ele( `Toolbar`
                )->tag( `Text`
                    )->a( n = `text` v = |{ client->_bind( s_cmp2-name ) } - { client->_bind( s_cmp2-productid ) }|
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://sys-cancel`
                    )->a( n = `press`   v = client->_event( val = `CMP_REMOVE` arg = `2` )
                    )->a( n = `tooltip` v = `Remove Product from Comparison`

            )->end(
        )->end(
        )->ele( `HBox`
            )->a( n = `class` v = `comparebox`

            )->ele( `VBox`
                )->ele( `Image`
                    )->a( n = `src`          v = client->_bind( s_cmp2-pictureurl )
                    )->a( n = `alt`          v = `Enlarge picture of product`
                    )->a( n = `densityAware` b = abap_false
                    )->a( n = `class`        v = `sapUiSmallMarginTop`
                    )->a( n = `width`        v = `100%`
                    )->a( n = `height`       v = `100%`

                    )->ele( `detailBox`
                        )->ele( `LightBox`
                            )->ele( `imageContent`
                                )->tag( `LightBoxItem`
                                    )->a( n = `imageSrc` v = client->_bind( s_cmp2-pictureurl )
                                    )->a( n = `title`    v = client->_bind( s_cmp2-name )

                            )->end(
                        )->end(
                    )->end(
                )->end(
            )->end(
            )->ele( `VBox`
                )->a( n = `alignItems` v = `End`

                )->tag( `ObjectListItem`
                    )->a( n = `class`      v = `productPrice welcomePrice`
                    )->a( n = `number`     v = client->_bind( s_cmp2-price_text )
                    )->a( n = `numberUnit` v = `EUR`
                )->tag( `ObjectStatus`
                    )->a( n = `class` v = `sapUiSmallMarginBottom`
                    )->a( n = `text`  v = client->_bind( s_cmp2-status_text )
                    )->a( n = `state` v = client->_bind( s_cmp2-status_state )
                )->tag( `Button`
                    )->a( n = `text`  v = `Add to Cart`
                    )->a( n = `type`  v = `Emphasized`
                    )->a( n = `press` v = client->_event( val = `CMP_ADD_TO_CART` arg = `2` )

            )->end(
        )->end(
        )->ele( n = `Form` ns = `form`
            )->a( n = `editable` b = abap_false

            )->ele( n = `layout` ns = `form`
                )->tag( n = `ResponsiveGridLayout` ns = `form`
                    )->a( n = `labelSpanXL`             v = `12`
                    )->a( n = `labelSpanL`              v = `12`
                    )->a( n = `labelSpanM`              v = `12`
                    )->a( n = `labelSpanS`              v = `12`
                    )->a( n = `adjustLabelSpan`         b = abap_false
                    )->a( n = `emptySpanXL`             v = `4`
                    )->a( n = `emptySpanL`              v = `4`
                    )->a( n = `emptySpanM`              v = `4`
                    )->a( n = `emptySpanS`              v = `0`
                    )->a( n = `singleContainerFullSize` b = abap_false

            )->end(
            )->ele( n = `formContainers` ns = `form`
                )->ele( n = `FormContainer` ns = `form`
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Supplier`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp2-suppliername )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Description`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp2-shortdescription )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Weight`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp2-weight_text )

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Measures`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = client->_bind( s_cmp2-measures_text ) ).

    box->ele( `Panel`
        )->a( n = `id`      v = `placeholder`
        )->a( n = `visible` v = client->_bind( cmp_placeholder )

        )->ele( `headerToolbar`
            )->ele( `Toolbar`
                )->tag( `Text`
                    )->a( n = `text` v = `How to Compare Products`

            )->end(
        )->end(
        )->ele( n = `Form` ns = `form`
            )->a( n = `editable` b = abap_false

            )->ele( n = `layout` ns = `form`
                )->tag( n = `ResponsiveGridLayout` ns = `form`
                    )->a( n = `labelSpanXL`             v = `12`
                    )->a( n = `labelSpanL`              v = `12`
                    )->a( n = `labelSpanM`              v = `12`
                    )->a( n = `labelSpanS`              v = `12`
                    )->a( n = `adjustLabelSpan`         b = abap_false
                    )->a( n = `emptySpanXL`             v = `4`
                    )->a( n = `emptySpanL`              v = `4`
                    )->a( n = `emptySpanM`              v = `4`
                    )->a( n = `emptySpanS`              v = `0`
                    )->a( n = `singleContainerFullSize` b = abap_false

            )->end(
            )->ele( n = `formContainers` ns = `form`
                )->ele( n = `FormContainer` ns = `form`
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Add`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = `Choose 'Compare' for each product you want to add to the comparison.`

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Compare`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = `As soon as you have selected two products, you can compare the specifications.`

                        )->end(
                    )->end(
                    )->ele( n = `FormElement` ns = `form`
                        )->a( n = `label` v = `Remove`

                        )->ele( n = `fields` ns = `form`
                            )->tag( `Text`
                                )->a( n = `text` v = `Choose 'x' for a product to remove it from the selection.` ).

  ENDMETHOD.


  METHOD page_cart.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA content TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp13 TYPE string_table.
    DATA temp15 TYPE string_table.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `page-cart`
        )->a( n = `title`            v = client->_bind( cart_title )
        )->a( n = `backgroundDesign` v = `Solid`
        )->a( n = `showNavButton`    v = client->_bind( small_screen )
        )->a( n = `navButtonPress`   v = client->_event( `BACK` )
        )->a( n = `showFooter`       b = abap_true ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Shopping Cart`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Items in Shopping Cart`
            )->a( n = `footerRole`   v = `Region`
            )->a( n = `footerLabel`  v = `Shopping Cart Footer`
            )->a( n = `headerRole`   v = `Region`
            )->a( n = `headerLabel`  v = `Shopping Cart Header` ).

    " the cfg> model of Cart.controller: inDelete switches the two lists into
    " Delete mode, hides Edit and Proceed and shows Save Changes
    page->ele( `headerContent`
        )->tag( `Button`
            )->a( n = `id`      v = `editButton`
            )->a( n = `icon`    v = `sap-icon://edit`
            )->a( n = `enabled` v = client->_bind( cart_any )
            )->a( n = `visible` v = |\{= !${ client->_bind( in_delete ) } \}|
            )->a( n = `press`   v = client->_event( `EDIT_TOGGLE` )
            )->a( n = `tooltip` v = `Edit your cart` ).

    page->ele( `footer`
        )->ele( `Toolbar`
            )->tag( `Text`
                )->a( n = `id`    v = `totalPriceText`
                )->a( n = `text`  v = client->_bind( cart_total )
                )->a( n = `class` v = `sapUiTinyMarginBegin`
            )->tag( `ToolbarSpacer`
            )->tag( `Button`
                )->a( n = `id`      v = `proceedButton`
                )->a( n = `type`    v = `Accept`
                )->a( n = `text`    v = `Proceed`
                )->a( n = `enabled` v = client->_bind( cart_filled )
                )->a( n = `visible` v = |\{= !${ client->_bind( in_delete ) } \}|
                )->a( n = `press`   v = client->_event( `PROCEED` )
            )->tag( `Button`
                )->a( n = `id`      v = `doneButton`
                )->a( n = `text`    v = `Save Changes`
                )->a( n = `enabled` b = abap_true
                )->a( n = `visible` v = client->_bind( in_delete )
                )->a( n = `press`   v = client->_event( `EDIT_TOGGLE` ) ).

    content = page->ele( `content` ).

    " a row of either list opens its product: on a desktop through the
    " SingleSelectMaster selection (onEntryListSelect), on a phone through the
    " item press (onEntryListPress) - which also closes the cart
    CLEAR temp13.
    INSERT `entryList` INTO TABLE temp13.
    INSERT `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` INTO TABLE temp13.
    content->ele( `List`
        )->a( n = `delete`          v = client->_event( val   = `CART_DELETE`
                                                        t_arg = temp13 )
        )->a( n = `id`              v = `entryList`
        )->a( n = `items`           v = client->_bind( t_cart )
        )->a( n = `mode`            v = |\{= ${ client->_bind( in_delete ) } ? 'Delete' : $\{device>/system/phone\} ? 'None' : 'SingleSelectMaster' \}|
        )->a( n = `noDataText`      v = `Your cart is empty`
        )->a( n = `selectionChange` v = client->_event( val = `CART_SELECT`
                                                        arg = `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` )

        )->ele( `headerToolbar`
            )->ele( `Toolbar`
                )->tag( `Title`
                    )->a( n = `level`      v = `H6`
                    )->a( n = `text`       v = `Items in Shopping Cart`
                    )->a( n = `titleStyle` v = `H6`

            )->end(
        )->end(
        )->ele( `items`
            )->ele( `ObjectListItem`
                )->a( n = `intro`            v = `{QUANTITY} x`
                )->a( n = `type`             v = |\{= ${ client->_bind( in_delete ) } ? 'Inactive' : $\{device>/system/phone\} ? 'Active' : 'Inactive' \}|
                )->a( n = `icon`             v = `{PICTUREURL}`
                )->a( n = `title`            v = `{NAME}`
                )->a( n = `number`           v = `{PRICE_TEXT}`
                )->a( n = `numberUnit`       v = `EUR`
                )->a( n = `press`            v = client->_event( val = `CART_PRESS` arg = `${PRODUCTID}` )
                )->a( n = `iconDensityAware` b = abap_false

                )->ele( `attributes`
                    )->tag( `ObjectAttribute`
                        )->a( n = `active` b = abap_true
                        )->a( n = `press`  v = client->_event( val = `SAVE_LATER` arg = `${PRODUCTID}` )
                        )->a( n = `text`   v = `Save for Later`

                )->end(
                )->ele( `firstStatus`
                    )->tag( `ObjectStatus`
                        )->a( n = `text`  v = `{STATUS_TEXT}`
                        )->a( n = `state` v = `{STATUS_STATE}` ).

    CLEAR temp15.
    INSERT `saveForLaterList` INTO TABLE temp15.
    INSERT `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` INTO TABLE temp15.
    content->ele( `List`
        )->a( n = `delete`          v = client->_event( val   = `CART_DELETE`
                                                        t_arg = temp15 )
        )->a( n = `id`              v = `saveForLaterList`
        )->a( n = `items`           v = client->_bind( t_saved )
        )->a( n = `mode`            v = |\{= ${ client->_bind( in_delete ) } ? 'Delete' : $\{device>/system/phone\} ? 'None' : 'SingleSelectMaster' \}|
        )->a( n = `noDataText`      v = `No items saved for later`
        )->a( n = `selectionChange` v = client->_event( val = `CART_SELECT`
                                                        arg = `${$parameters>/listItem}.getBindingContext().getProperty('PRODUCTID')` )

        )->ele( `headerToolbar`
            )->ele( `Toolbar`
                )->tag( `Title`
                    )->a( n = `level`      v = `H6`
                    )->a( n = `text`       v = `Items saved for later`
                    )->a( n = `titleStyle` v = `H6`

            )->end(
        )->end(
        )->ele( `items`
            )->ele( `ObjectListItem`
                )->a( n = `intro`            v = `{QUANTITY} x`
                )->a( n = `type`             v = |\{= ${ client->_bind( in_delete ) } ? 'Inactive' : $\{device>/system/phone\} ? 'Active' : 'Inactive' \}|
                )->a( n = `icon`             v = `{PICTUREURL}`
                )->a( n = `title`            v = `{NAME}`
                )->a( n = `number`           v = `{PRICE_TEXT}`
                )->a( n = `numberUnit`       v = `EUR`
                )->a( n = `press`            v = client->_event( val = `CART_PRESS` arg = `${PRODUCTID}` )
                )->a( n = `iconDensityAware` b = abap_false

                )->ele( `attributes`
                    )->tag( `ObjectAttribute`
                        )->a( n = `active` b = abap_true
                        )->a( n = `press`  v = client->_event( val = `ADD_BACK` arg = `${PRODUCTID}` )
                        )->a( n = `text`   v = `Add to Shopping Cart`

                )->end(
                )->ele( `firstStatus`
                    )->tag( `ObjectStatus`
                        )->a( n = `text`  v = `{STATUS_TEXT}`
                        )->a( n = `state` v = `{STATUS_STATE}` ).

  ENDMETHOD.


  METHOD page_welcome.

    " the i18n bundle's two-line carousel texts (`\r\n` in the properties file)
    " carry cl_abap_char_utilities=>newline. A literal line break survives the
    " attribute: the builder writes it as the character reference `&#xA;`,
    " which XML attribute-value normalization - it turns a raw LF into a plain
    " space - then leaves alone.
    "
    " core:require as the original's view declares it: the tiles' prices are
    " a CurrencyType binding
    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA content TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp17 TYPE string_table.
    DATA promoted TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA viewed TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA favorite TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`           v = `page-welcome`
        )->a( n = `core:require` v = `{CurrencyType: 'sap/ui/model/type/Currency'}` ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Welcome Page`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Selected Products`
            )->a( n = `headerRole`   v = `Region`
            )->a( n = `headerLabel`  v = `Welcome Header` ).

    page->ele( `customHeader`
        )->ele( `Bar`
            )->ele( `contentLeft`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://menu2`
                    )->a( n = `press`   v = client->_event( `SHOW_CATEGORIES` )
                    )->a( n = `visible` v = client->_bind( small_screen )

            )->end(
            )->ele( `contentMiddle`
                )->tag( `Title`
                    )->a( n = `level`   v = `H2`
                    )->a( n = `text`    v = `Welcome to the Shopping Cart`
                    )->a( n = `tooltip` v = `This demo app shows you how to use the sap.m library for a classical shopping cart. ` &&
                                            `You can browse and search a catalog of products, add the chosen products to your ` &&
                                            `shopping cart and, once happy with your selection order the cart contents.`

            )->end(
            )->ele( `contentRight`
                )->tag( `Button`
                    )->a( n = `icon`    v = `sap-icon://customer`
                    )->a( n = `tooltip` v = `Login`
                    )->a( n = `press`   v = client->_event( `AVATAR` )
                )->tag( `ToggleButton`
                    )->a( n = `icon`    v = `sap-icon://cart`
                    " what the original binds: `{= ${layout}.startsWith('ThreeColumns') }`.
                    " Derived from the bound layout rather than from a flag of its
                    " own, so the button on the OTHER page follows too - and an
                    " expression binding cannot be written back, which a two-way
                    " bound `pressed` would be, inverting TOGGLE_CART twice
                    )->a( n = `pressed` v = |\{= ${ client->_bind( layout ) }.startsWith('ThreeColumns') \}|
                    )->a( n = `tooltip` v = `Show Shopping Cart`
                    )->a( n = `press`   v = client->_event( val = `TOGGLE_CART` arg = `welcome` ) ).

    content = page->ele( `content` ).

    " the app's style.css, rule for rule, under the same `.sapUiDemoCart`
    " scope - the class the App and the FlexibleColumnLayout carry here as
    " there. \{ \} escaped: the XMLView parser reads an unescaped brace as a
    " binding
    content->tag( n = `HTML` ns = `core`
        )->a( n = `content` v = `<style>.sapUiDemoCart .welcomePrice\{width:100%;padding:0;border-bottom-width:0\}` &&
                                `.sapUiDemoCart .welcomeCarouselText\{color:white;display:block;position:fixed;bottom:0;` &&
                                `padding:1rem;font-size:1.5rem;width:100%;text-shadow:0 0 0.125rem black\}` &&
                                `.productPrice\{background-color:transparent\}` &&
                                `.comparebox > div\{width:48%;margin-left:1%;margin-right:1%\}</style>` ).

    " the welcome carousel. Its four teaser images are files of the demo app
    " itself - `sap/ui/demo/cart/img/...` resolved by sap.ui.require.toUrl
    " against the app's own webapp root - so they come from the demo kit's
    " deployed copy of that folder (c_img), the same rule c_base follows for
    " the product pictures
    CLEAR temp17.
    INSERT `CAROUSEL_TICK` INTO TABLE temp17.
    INSERT c_carousel_ms INTO TABLE temp17.
    INSERT `X` INTO TABLE temp17.
    content->ele( n = `BlockLayout` ns = `l`
        )->a( n = `background` v = `Light`

        )->ele( n = `BlockLayoutRow` ns = `l`
            )->ele( n = `BlockLayoutCell` ns = `l`
                )->a( n = `class` v = `sapUiNoContentPadding`

                " a page change restarts the eight-second wait
                " (onCarouselPageChanged): START_TIMER has one slot per app,
                " so arming it again replaces the pending tick - in the
                " browser, with no round-trip. `X` as in main( ): no busy
                " overlay for the tick
                )->ele( `Carousel`
                    )->a( n = `id`                v = `welcomeCarousel`
                    )->a( n = `showPageIndicator` v = `false`
                    )->a( n = `loop`              v = `true`
                    )->a( n = `pageChanged`       v = client->follow_up_action( val   = client->cs_event-start_timer
                                                                                t_arg = temp17 )
                    )->a( n = `visible`           v = `{=!${device>/system/phone}}`
                    )->a( n = `tooltip`           v = `This demo app shows you how to use the sap.m library for a classical shopping cart. ` &&
                                                     `You can browse and search a catalog of products, add the chosen products to your ` &&
                                                     `shopping cart and, once happy with your selection order the cart contents.`

                    )->ele( `pages`
                        )->ele( `VBox`
                            )->a( n = `id`         v = `carouselShipping`
                            )->a( n = `renderType` v = `Bare`

                            )->tag( `Image`
                                )->a( n = `src`    t = |{ c_img }Shipping_273087.jpg|
                                )->a( n = `width`  v = `100%`
                                )->a( n = `height` v = `100%`
                            )->tag( `Text`
                                )->a( n = `text`  t = |Enjoy free shipping{ cl_abap_char_utilities=>newline }for orders over 50 Euro|
                                )->a( n = `class` v = `welcomeCarouselText`

                        )->end(
                        )->ele( `VBox`
                            )->a( n = `id`         v = `carouselInviteFriend`
                            )->a( n = `renderType` v = `Bare`

                            )->tag( `Image`
                                )->a( n = `src`    t = |{ c_img }InviteFriend_276352.jpg|
                                )->a( n = `width`  v = `100%`
                                )->a( n = `height` v = `100%`
                            )->tag( `Text`
                                )->a( n = `text`  t = |Refer a Friend{ cl_abap_char_utilities=>newline } Get 20 Euro credit!|
                                )->a( n = `class` v = `welcomeCarouselText`

                        )->end(
                        )->ele( `VBox`
                            )->a( n = `id`         v = `carouselTablet`
                            )->a( n = `renderType` v = `Bare`

                            )->tag( `Image`
                                )->a( n = `src`    t = |{ c_img }Tablet_275777.jpg|
                                )->a( n = `width`  v = `100%`
                                )->a( n = `height` v = `100%`
                            )->tag( `Text`
                                )->a( n = `text`  t = |Deal of the Day{ cl_abap_char_utilities=>newline }10% on all tablets!|
                                )->a( n = `class` v = `welcomeCarouselText`

                        )->end(
                        )->ele( `VBox`
                            )->a( n = `id`         v = `carouselCreditCard`
                            )->a( n = `renderType` v = `Bare`

                            )->tag( `Image`
                                )->a( n = `src`    t = |{ c_img }CreditCard_277268.jpg|
                                )->a( n = `width`  v = `100%`
                                )->a( n = `height` v = `100%`
                            )->tag( `Text`
                                )->a( n = `text`  t = |Pay fast and safely{ cl_abap_char_utilities=>newline }with Credit Card|
                                )->a( n = `class` v = `welcomeCarouselText` ).

    " Promoted Items. The panel's rows are an aggregation binding on the
    " BlockLayoutRow's `content`, with the cell as its template - the original's
    " own shape, one tile per featured product
    promoted = content->ele( `Panel`
        )->a( n = `id`               v = `panelPromoted`
        )->a( n = `accessibleRole`   v = `Region`
        )->a( n = `backgroundDesign` v = `Transparent`
        )->a( n = `class`            v = `sapUiNoContentPadding` ).

    promoted->ele( `headerToolbar`
        )->ele( `Toolbar`
            )->tag( `Title`
                )->a( n = `text`       v = `Promoted Items`
                )->a( n = `level`      v = `H3`
                )->a( n = `titleStyle` v = `H2`
                )->a( n = `class`      v = `sapUiMediumMarginTopBottom` ).

    promoted->ele( `content`
        )->ele( n = `BlockLayout` ns = `l`
            )->a( n = `background` v = `Dashboard`

            )->ele( n = `BlockLayoutRow` ns = `l`
                )->a( n = `id`      v = `promotedRow`
                )->a( n = `content` v = client->_bind( t_promoted )

                )->ele( n = `content` ns = `l`
                    )->ele( n = `BlockLayoutCell` ns = `l`
                        )->ele( n = `Grid` ns = `l`
                            )->a( n = `defaultSpan` v = `XL12 L12 M12 S12`
                            )->a( n = `vSpacing`    v = `0`
                            )->a( n = `hSpacing`    v = `0`

                            )->ele( `FlexBox`
                                )->a( n = `height`     v = `3.5rem`
                                )->a( n = `renderType` v = `Bare`

                                )->ele( n = `VerticalLayout` ns = `l`
                                    )->tag( `ObjectIdentifier`
                                        )->a( n = `title`       v = `{NAME}`
                                        )->a( n = `titleActive` v = `true`
                                        )->a( n = `titlePress`  v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                        )->a( n = `tooltip`     v = `Open details for {NAME}`
                                        )->a( n = `class`       v = `sapUiTinyMarginBottom`
                                    )->tag( `ObjectStatus`
                                        )->a( n = `text`  v = `{STATUS_TEXT}`
                                        )->a( n = `state` v = `{STATUS_STATE}`

                                )->end(
                            )->end(
                            )->ele( `FlexBox`
                                )->a( n = `renderType`     v = `Bare`
                                )->a( n = `justifyContent` v = `Center`

                                )->tag( `Image`
                                    )->a( n = `src`          v = `{PICTUREURL}`
                                    )->a( n = `densityAware` v = `false`
                                    )->a( n = `width`        v = `50%`
                                    )->a( n = `height`       v = `50%`
                                    )->a( n = `press`        v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                    )->a( n = `tooltip`      v = `Open details for {NAME}`
                                    )->a( n = `alt`          v = `This image shows {NAME}`

                            )->end(
                            )->ele( `Button`
                                )->a( n = `tooltip` v = `Add to Shopping Cart`
                                )->a( n = `type`    v = `Emphasized`
                                )->a( n = `press`   v = client->_event( val = `ADD_TO_CART` arg = `${PRODUCTID}` )
                                )->a( n = `icon`    v = `sap-icon://cart-3`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL4 L4 M4 S4`

                                )->end(
                            )->end(
                            )->ele( `ObjectListItem`
                                )->a( n = `class`      v = `welcomePrice`
                                " the original's CurrencyType binding, formatted in the
                                " browser's locale - not the price formatter the lists use
                                )->a( n = `number`     v = `{ parts: [ { path: 'PRICE' }, { path: 'CURRENCYCODE' } ], type: 'CurrencyType', formatOptions: { showMeasure: false } }`
                                )->a( n = `numberUnit` v = `{CURRENCYCODE}`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL8 L8 M8 S8` ).

    viewed = content->ele( `Panel`
        )->a( n = `id`               v = `panelViewed`
        )->a( n = `accessibleRole`   v = `Region`
        )->a( n = `backgroundDesign` v = `Transparent`
        )->a( n = `class`            v = `sapUiNoContentPadding` ).

    viewed->ele( `headerToolbar`
        )->ele( `Toolbar`
            )->tag( `Title`
                )->a( n = `text`       v = `Recently Viewed Items`
                )->a( n = `level`      v = `H3`
                )->a( n = `titleStyle` v = `H2`
                )->a( n = `class`      v = `sapUiMediumMarginTopBottom` ).

    viewed->ele( `content`
        )->ele( n = `BlockLayout` ns = `l`
            )->a( n = `background` v = `Dashboard`

            )->ele( n = `BlockLayoutRow` ns = `l`
                )->a( n = `id`      v = `viewedRow`
                )->a( n = `content` v = client->_bind( t_viewed )

                )->ele( n = `content` ns = `l`
                    )->ele( n = `BlockLayoutCell` ns = `l`
                        )->a( n = `class` v = `sapUiContentPadding`

                        )->ele( n = `Grid` ns = `l`
                            )->a( n = `defaultSpan` v = `XL12 L12 M12 S12`
                            )->a( n = `vSpacing`    v = `0`
                            )->a( n = `hSpacing`    v = `0`

                            )->ele( `FlexBox`
                                )->a( n = `height`     v = `3.5rem`
                                )->a( n = `renderType` v = `Bare`

                                )->ele( n = `VerticalLayout` ns = `l`
                                    )->tag( `ObjectIdentifier`
                                        )->a( n = `title`       v = `{NAME}`
                                        )->a( n = `tooltip`     v = `Open details for {NAME}`
                                        )->a( n = `titleActive` v = `true`
                                        )->a( n = `titlePress`  v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                        )->a( n = `class`       v = `sapUiTinyMarginBottom`
                                    )->tag( `ObjectStatus`
                                        )->a( n = `text`  v = `{STATUS_TEXT}`
                                        )->a( n = `state` v = `{STATUS_STATE}`

                                )->end(
                            )->end(
                            )->ele( `FlexBox`
                                )->a( n = `renderType`     v = `Bare`
                                )->a( n = `justifyContent` v = `Center`

                                )->tag( `Image`
                                    )->a( n = `src`     v = `{PICTUREURL}`
                                    )->a( n = `width`   v = `100%`
                                    )->a( n = `height`  v = `100%`
                                    )->a( n = `press`   v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                    )->a( n = `tooltip` v = `Open details for {NAME}`
                                    )->a( n = `alt`     v = `This image shows {NAME}`

                            )->end(
                            )->ele( `Button`
                                )->a( n = `tooltip` v = `Add to Shopping Cart`
                                )->a( n = `press`   v = client->_event( val = `ADD_TO_CART` arg = `${PRODUCTID}` )
                                )->a( n = `icon`    v = `sap-icon://cart-3`
                                )->a( n = `type`    v = `Emphasized`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL4 L4 M4 S4`

                                )->end(
                            )->end(
                            )->ele( `ObjectListItem`
                                )->a( n = `class`      v = `welcomePrice`
                                " the original's CurrencyType binding, formatted in the
                                " browser's locale - not the price formatter the lists use
                                )->a( n = `number`     v = `{ parts: [ { path: 'PRICE' }, { path: 'CURRENCYCODE' } ], type: 'CurrencyType', formatOptions: { showMeasure: false } }`
                                )->a( n = `numberUnit` v = `{CURRENCYCODE}`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL8 L8 M8 S8` ).

    favorite = content->ele( `Panel`
        )->a( n = `id`               v = `panelFavorite`
        )->a( n = `accessibleRole`   v = `Region`
        )->a( n = `backgroundDesign` v = `Transparent`
        )->a( n = `class`            v = `sapUiNoContentPadding` ).

    favorite->ele( `headerToolbar`
        )->ele( `Toolbar`
            )->tag( `Title`
                )->a( n = `text`       v = `Favorites`
                )->a( n = `level`      v = `H3`
                )->a( n = `titleStyle` v = `H2`
                )->a( n = `class`      v = `sapUiMediumMarginTopBottom` ).

    favorite->ele( `content`
        )->ele( n = `BlockLayout` ns = `l`
            )->a( n = `background` v = `Dashboard`

            )->ele( n = `BlockLayoutRow` ns = `l`
                )->a( n = `id`      v = `favoriteRow`
                )->a( n = `content` v = client->_bind( t_favorite )

                )->ele( n = `content` ns = `l`
                    )->ele( n = `BlockLayoutCell` ns = `l`
                        )->a( n = `class` v = `sapUiContentPadding`

                        )->ele( n = `Grid` ns = `l`
                            )->a( n = `defaultSpan` v = `XL12 L12 M12 S12`
                            )->a( n = `vSpacing`    v = `0`
                            )->a( n = `hSpacing`    v = `0`

                            )->ele( `FlexBox`
                                )->a( n = `height`     v = `3.5rem`
                                )->a( n = `renderType` v = `Bare`

                                )->ele( n = `VerticalLayout` ns = `l`
                                    )->tag( `ObjectIdentifier`
                                        )->a( n = `title`       v = `{NAME}`
                                        )->a( n = `tooltip`     v = `Open details for {NAME}`
                                        )->a( n = `titleActive` v = `true`
                                        )->a( n = `titlePress`  v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                        )->a( n = `class`       v = `sapUiTinyMarginBottom`
                                    )->tag( `ObjectStatus`
                                        )->a( n = `text`  v = `{STATUS_TEXT}`
                                        )->a( n = `state` v = `{STATUS_STATE}`

                                )->end(
                            )->end(
                            )->ele( `FlexBox`
                                )->a( n = `renderType`     v = `Bare`
                                )->a( n = `justifyContent` v = `Center`

                                )->tag( `Image`
                                    )->a( n = `src`     v = `{PICTUREURL}`
                                    )->a( n = `width`   v = `100%`
                                    )->a( n = `height`  v = `100%`
                                    )->a( n = `press`   v = client->_event( val = `PRODUCT` arg = `${PRODUCTID}` )
                                    )->a( n = `tooltip` v = `Open details for {NAME}`
                                    )->a( n = `alt`     v = `This image shows {NAME}`

                            )->end(
                            )->ele( `Button`
                                )->a( n = `tooltip` v = `Add to Shopping Cart`
                                )->a( n = `type`    v = `Emphasized`
                                )->a( n = `press`   v = client->_event( val = `ADD_TO_CART` arg = `${PRODUCTID}` )
                                )->a( n = `icon`    v = `sap-icon://cart-3`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL4 L4 M4 S4`

                                )->end(
                            )->end(
                            )->ele( `ObjectListItem`
                                )->a( n = `class`      v = `welcomePrice`
                                " the original's CurrencyType binding, formatted in the
                                " browser's locale - not the price formatter the lists use
                                )->a( n = `number`     v = `{ parts: [ { path: 'PRICE' }, { path: 'CURRENCYCODE' } ], type: 'CurrencyType', formatOptions: { showMeasure: false } }`
                                )->a( n = `numberUnit` v = `{CURRENCYCODE}`

                                )->ele( `layoutData`
                                    )->tag( n = `GridData` ns = `l`
                                        )->a( n = `span` v = `XL8 L8 M8 S8` ).

  ENDMETHOD.


  METHOD page_checkout.

    " Checkout.view.xml is one NavContainer with two pages - the wizard and
    " its summary - and sits in the begin column, which the checkout route
    " shows alone (OneColumn)
    DATA checkout TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA temp19 TYPE string_table.
    DATA wizard TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA contents TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA payment TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA credit TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA bank TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA cod TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA invoice TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA delivery TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA delivery_type TYPE REF TO /z2ui5/cl_ui5_view_builder.
    checkout = parent->ele( `NavContainer`
        )->a( n = `id` v = `wizardNavContainer`

        )->ele( `pages` ).

    page = checkout->ele( `Page`
        )->a( n = `id`    v = `wizardContentPage`
        )->a( n = `title` v = `Checkout` ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Checkout`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Checkout Wizard`
            )->a( n = `footerRole`   v = `Region`
            )->a( n = `footerLabel`  v = `Checkout Footer` ).

    page->ele( `headerContent`
        )->tag( `Button`
            )->a( n = `id`    v = `wizardReturnToShopButton`
            )->a( n = `type`  v = `Emphasized`
            )->a( n = `text`  v = `Return to Shop`
            )->a( n = `press` v = client->_event( `RETURN_TO_SHOP` ) ).

    " the footer bar shows while the message model holds a message; its
    " button opens the MessagePopover of dialogs( ) at itself, in the browser
    CLEAR temp19.
    INSERT `messagePopover` INTO TABLE temp19.
    INSERT `openBy` INTO TABLE temp19.
    INSERT `showPopoverButton` INTO TABLE temp19.
    page->ele( `footer`
        )->ele( `Bar`
            )->a( n = `id`      v = `wizardFooterBar`
            )->a( n = `visible` v = |\{= ${ client->_bind( msg_count ) } === 0 ? false : true \}|

            )->ele( `contentLeft`
                )->tag( `Button`
                    )->a( n = `id`    v = `showPopoverButton`
                    )->a( n = `icon`  v = `sap-icon://message-popup`
                    )->a( n = `text`  v = client->_bind( msg_count )
                    )->a( n = `type`  v = `Emphasized`
                    )->a( n = `press` v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                    t_arg = temp19 ) ).

    " enableBranching + subsequentSteps is what lets the payment type pick the
    " step after it; the branch itself is set from the backend with
    " setNextStep, and re-issued on every render (see view_display)
    wizard = page->ele( `content`
        )->ele( `Wizard`
            )->a( n = `id`               v = `shoppingCartWizard`
            )->a( n = `complete`         v = client->_event( `WIZARD_COMPLETE` )
            )->a( n = `enableBranching`  b = abap_true
            )->a( n = `finishButtonText` v = `Order Summary` ).

    contents = wizard->ele( `WizardStep`
        )->a( n = `id`       v = `contentsStep`
        )->a( n = `nextStep` v = `paymentTypeStep`
        )->a( n = `title`    v = `Items`
        )->a( n = `icon`     v = `sap-icon://cart` ).

    contents->ele( `List`
        )->a( n = `id`         v = `checkoutEntryList`
        )->a( n = `noDataText` v = `Your cart is empty`
        )->a( n = `items`      v = client->_bind( t_cart )

        )->ele( `items`
            )->ele( `ObjectListItem`
                )->a( n = `intro`            v = `{QUANTITY} x`
                )->a( n = `icon`             v = `{PICTUREURL}`
                )->a( n = `title`            v = `{NAME}`
                )->a( n = `number`           v = `{PRICE_TEXT}`
                )->a( n = `numberUnit`       v = `EUR`
                )->a( n = `iconDensityAware` b = abap_false

                )->ele( `firstStatus`
                    )->tag( `ObjectStatus`
                        )->a( n = `text`  v = `{STATUS_TEXT}`
                        )->a( n = `state` v = `{STATUS_STATE}` ).

    contents->ele( `Bar`
        )->ele( `contentRight`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cart_total ) ).

    payment = wizard->ele( `WizardStep`
        )->a( n = `id`              v = `paymentTypeStep`
        )->a( n = `title`           v = `Payment Type`
        )->a( n = `subsequentSteps` v = `creditCardStep, bankAccountStep, cashOnDeliveryStep`
        )->a( n = `icon`            v = `sap-icon://money-bills` ).

    payment->tag( `Text`
        )->a( n = `class` v = `sapUiSmallMarginBottom`
        )->a( n = `text`  v = `We accept all major credit cards with no additional charging. ` &&
                              `Bank transfer and cash on delivery are only possible for inland deliveries. ` &&
                              `For those, we will charge additional 2.99 EUR. ` &&
                              `Orders payed with bank transfer, will be shipped direcly after the payment is received.` ).

    payment->ele( `HBox`
        )->a( n = `renderType`     v = `Bare`
        )->a( n = `alignItems`     v = `Center`
        )->a( n = `justifyContent` v = `Center`
        )->a( n = `width`          v = `100%`

        )->ele( `SegmentedButton`
            )->a( n = `selectionChange` v = client->_event( `PAY_TYPE` )
            )->a( n = `id`              v = `paymentMethodSelection`
            )->a( n = `selectedKey`     v = client->_bind( pay_type )

            )->ele( `items`
                )->tag( `SegmentedButtonItem`
                    )->a( n = `id`   v = `payViaCC`
                    )->a( n = `key`  v = `Credit Card`
                    )->a( n = `text` v = `Credit Card`
                )->tag( `SegmentedButtonItem`
                    )->a( n = `id`   v = `payViaBank`
                    )->a( n = `key`  v = `Bank Transfer`
                    )->a( n = `text` v = `Bank Transfer`
                )->tag( `SegmentedButtonItem`
                    )->a( n = `id`   v = `payViaCOD`
                    )->a( n = `key`  v = `Cash on Delivery`
                    )->a( n = `text` v = `Cash on Delivery` ).

    " the four forms below are the original's: required labels, its
    " placeholders, the MaskInputs and the MM/YYYY DatePicker of the card.
    " Every checked input carries the value state input_check( ) decides and
    " sends CHECK_INPUT on `change` - the event the original's
    " checkCreditCardStep & co. hang on - and every step with inputs sends
    " CHECK_STEP on `activate` (onCheckStepActivation). The original gives
    " each label XL4 L4 M4 S12 and each field XL8 L8 M8 S12 as GridData; the
    " form's label spans say the same once per form
    credit = wizard->ele( `WizardStep`
        )->a( n = `id`        v = `creditCardStep`
        )->a( n = `title`     v = `Credit Card Details`
        )->a( n = `icon`      v = `sap-icon://credit-card`
        )->a( n = `validated` v = client->_bind( cc_valid )
        )->a( n = `activate`  v = client->_event( val = `CHECK_STEP` arg = `creditCardStep` )
        )->a( n = `nextStep`  v = `invoiceStep` ).

    credit->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`    b = abap_true
        )->a( n = `layout`      v = `ResponsiveGridLayout`
        )->a( n = `labelSpanXL` v = `4`
        )->a( n = `labelSpanL`  v = `4`
        )->a( n = `labelSpanM`  v = `4`
        )->a( n = `labelSpanS`  v = `12`

        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text`     v = `Cardholder's Name`
                )->a( n = `labelFor` v = `creditCardHolderName`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `creditCardHolderName`
                )->a( n = `placeholder`    v = `Enter card holder name`
                )->a( n = `value`          v = client->_bind( cc_name )
                )->a( n = `valueState`     v = client->_bind( s_state-cc_name )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cc_name )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `CC_NAME` )
            )->tag( `Label`
                )->a( n = `text`     v = `Card Number`
                )->a( n = `labelFor` v = `creditCardNumber`
                )->a( n = `required` b = abap_true
            )->ele( `MaskInput`
                )->a( n = `id`                v = `creditCardNumber`
                )->a( n = `placeholder`       v = `Enter card number`
                )->a( n = `mask`              v = `CCCC-CCCC-CCCC-CCCC`
                )->a( n = `placeholderSymbol` v = `_`
                )->a( n = `value`             v = client->_bind( cc_number )
                )->a( n = `valueState`        v = client->_bind( s_state-cc_number )
                )->a( n = `valueStateText`    v = client->_bind( s_state_text-cc_number )
                )->a( n = `change`            v = client->_event( val = `CHECK_INPUT` arg = `CC_NUMBER` )

                )->ele( `rules`
                    )->tag( `MaskInputRule`
                        )->a( n = `maskFormatSymbol` v = `C`
                        )->a( n = `regex`            v = `[0-9]`

                )->end(
            )->end(
            )->tag( `Label`
                )->a( n = `text`     v = `Security Code`
                )->a( n = `labelFor` v = `creditCardSecurityNumber`
                )->a( n = `required` b = abap_true
            )->ele( `MaskInput`
                )->a( n = `id`                v = `creditCardSecurityNumber`
                )->a( n = `placeholder`       v = `Enter the 3-digits security number`
                )->a( n = `mask`              v = `CCC`
                )->a( n = `placeholderSymbol` v = `_`
                )->a( n = `value`             v = client->_bind( cc_code )
                )->a( n = `valueState`        v = client->_bind( s_state-cc_code )
                )->a( n = `valueStateText`    v = client->_bind( s_state_text-cc_code )
                )->a( n = `change`            v = client->_event( val = `CHECK_INPUT` arg = `CC_CODE` )

                )->ele( `rules`
                    )->tag( `MaskInputRule`
                        )->a( n = `maskFormatSymbol` v = `C`
                        )->a( n = `regex`            v = `[0-9]`

                )->end(
            )->end(
            " no `required` on this label in the original either: the asterisk
            " comes from the DatePicker's own `required`
            )->tag( `Label`
                )->a( n = `text` v = `Expiration Date (MM/YYYY)`
            )->tag( `DatePicker`
                )->a( n = `id`             v = `creditCardExpirationDate`
                )->a( n = `value`          v = client->_bind( cc_expire )
                )->a( n = `valueFormat`    v = `MM/YYYY`
                )->a( n = `displayFormat`  v = `MM/YYYY`
                )->a( n = `required`       b = abap_true
                )->a( n = `valueState`     v = client->_bind( s_state-cc_expire )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cc_expire )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `CC_EXPIRE` ) ).

    bank = wizard->ele( `WizardStep`
        )->a( n = `id`        v = `bankAccountStep`
        )->a( n = `title`     v = `Bank Account Details`
        )->a( n = `icon`      v = `sap-icon://official-service`
        )->a( n = `validated` b = abap_true
        )->a( n = `activate`  v = client->_event( `PAYMENT_PASSED` )
        )->a( n = `nextStep`  v = `invoiceStep` ).

    bank->ele( `Panel`
        )->ele( n = `Grid` ns = `l`
            )->a( n = `defaultSpan` v = `L6 M6 S10`
            )->a( n = `hSpacing`    v = `2`

            )->tag( `Label`
                )->a( n = `text`   v = `Beneficiary Name`
                )->a( n = `design` v = `Bold`
            )->tag( `Label`
                )->a( n = `text` v = `Singapore Hardware e-Commerce LTD`
            )->tag( `Label`
                )->a( n = `text`   v = `Bank`
                )->a( n = `design` v = `Bold`
            )->tag( `Label`
                )->a( n = `text` v = `CITY BANK, SINGAPORE BRANCH`
            )->tag( `Label`
                )->a( n = `text`   v = `Account Number`
                )->a( n = `design` v = `Bold`
            )->tag( `Label`
                )->a( n = `text` v = `06110702027218` ).

    cod = wizard->ele( `WizardStep`
        )->a( n = `id`        v = `cashOnDeliveryStep`
        )->a( n = `title`     v = `Details for Cash on Delivery`
        )->a( n = `icon`      v = `sap-icon://money-bills`
        )->a( n = `validated` v = client->_bind( cod_valid )
        )->a( n = `activate`  v = client->_event( val = `CHECK_STEP` arg = `cashOnDeliveryStep` )
        )->a( n = `nextStep`  v = `invoiceStep` ).

    cod->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`    b = abap_true
        )->a( n = `layout`      v = `ResponsiveGridLayout`
        )->a( n = `labelSpanXL` v = `4`
        )->a( n = `labelSpanL`  v = `4`
        )->a( n = `labelSpanM`  v = `4`
        )->a( n = `labelSpanS`  v = `12`

        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text`     v = `First Name`
                )->a( n = `labelFor` v = `cashOnDeliveryName`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `cashOnDeliveryName`
                )->a( n = `placeholder`    v = `Enter your first name`
                )->a( n = `value`          v = client->_bind( cod_firstname )
                )->a( n = `valueState`     v = client->_bind( s_state-cod_firstname )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cod_firstname )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `COD_FIRSTNAME` )
            )->tag( `Label`
                )->a( n = `text`     v = `Last Name`
                )->a( n = `labelFor` v = `cashOnDeliveryLastName`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `cashOnDeliveryLastName`
                )->a( n = `placeholder`    v = `Enter your last name`
                )->a( n = `value`          v = client->_bind( cod_lastname )
                )->a( n = `valueState`     v = client->_bind( s_state-cod_lastname )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cod_lastname )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `COD_LASTNAME` )
            )->tag( `Label`
                )->a( n = `text`     v = `Phone Number`
                )->a( n = `labelFor` v = `cashOnDeliveryPhoneNumber`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `cashOnDeliveryPhoneNumber`
                )->a( n = `placeholder`    v = `Enter your phone number`
                )->a( n = `value`          v = client->_bind( cod_phone )
                )->a( n = `valueState`     v = client->_bind( s_state-cod_phone )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cod_phone )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `COD_PHONE` )
            )->tag( `Label`
                )->a( n = `text`     v = `E-mail Address`
                )->a( n = `labelFor` v = `cashOnDeliveryEmail`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `cashOnDeliveryEmail`
                )->a( n = `placeholder`    v = `Enter your email address`
                )->a( n = `value`          v = client->_bind( cod_email )
                )->a( n = `valueState`     v = client->_bind( s_state-cod_email )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-cod_email )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `COD_EMAIL` ) ).

    invoice = wizard->ele( `WizardStep`
        )->a( n = `id`              v = `invoiceStep`
        )->a( n = `title`           v = `Invoice Address`
        )->a( n = `icon`            v = `sap-icon://sales-quote`
        )->a( n = `validated`       v = client->_bind( inv_valid )
        )->a( n = `activate`        v = client->_event( val = `CHECK_STEP` arg = `invoiceStep` )
        )->a( n = `subsequentSteps` v = `deliveryAddressStep, deliveryTypeStep` ).

    invoice->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`    b = abap_true
        )->a( n = `layout`      v = `ResponsiveGridLayout`
        )->a( n = `labelSpanXL` v = `4`
        )->a( n = `labelSpanL`  v = `4`
        )->a( n = `labelSpanM`  v = `4`
        )->a( n = `labelSpanS`  v = `12`

        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Use Different Address for Delivery`
            )->tag( `CheckBox`
                )->a( n = `id`       v = `differentDeliveryAddress`
                )->a( n = `selected` v = client->_bind( del_different )
                )->a( n = `select`   v = client->_event( `DELIVERY_DIFFERENT` )
            )->tag( `Label`
                )->a( n = `text`     v = `Address`
                )->a( n = `labelFor` v = `invoiceAddressAddress`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `invoiceAddressAddress`
                )->a( n = `placeholder`    v = `Enter your street name and house number`
                )->a( n = `value`          v = client->_bind( inv_address )
                )->a( n = `valueState`     v = client->_bind( s_state-inv_address )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-inv_address )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `INV_ADDRESS` )
            )->tag( `Label`
                )->a( n = `text`     v = `City`
                )->a( n = `labelFor` v = `invoiceAddressCity`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `invoiceAddressCity`
                )->a( n = `placeholder`    v = `Enter your city`
                )->a( n = `value`          v = client->_bind( inv_city )
                )->a( n = `valueState`     v = client->_bind( s_state-inv_city )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-inv_city )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `INV_CITY` )
            )->tag( `Label`
                )->a( n = `text`     v = `Zip Code`
                )->a( n = `labelFor` v = `invoiceAddressZip`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `invoiceAddressZip`
                )->a( n = `placeholder`    v = `Enter your zip code`
                )->a( n = `value`          v = client->_bind( inv_zip )
                )->a( n = `valueState`     v = client->_bind( s_state-inv_zip )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-inv_zip )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `INV_ZIP` )
            )->tag( `Label`
                )->a( n = `text`     v = `Country`
                )->a( n = `labelFor` v = `invoiceAddressCountry`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `invoiceAddressCountry`
                )->a( n = `placeholder`    v = `Enter your country`
                )->a( n = `value`          v = client->_bind( inv_country )
                )->a( n = `valueState`     v = client->_bind( s_state-inv_country )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-inv_country )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `INV_COUNTRY` )
            )->tag( `Label`
                )->a( n = `text` v = `Note`
            )->tag( `TextArea`
                )->a( n = `id`          v = `invoiceAddressNote`
                )->a( n = `rows`        v = `8`
                )->a( n = `placeholder` v = `Additional comments (max 500 characters)`
                )->a( n = `value`       v = client->_bind( inv_note ) ).

    delivery = wizard->ele( `WizardStep`
        )->a( n = `id`        v = `deliveryAddressStep`
        )->a( n = `title`     v = `Shipping Address`
        )->a( n = `icon`      v = `sap-icon://sales-quote`
        )->a( n = `validated` v = client->_bind( del_valid )
        )->a( n = `activate`  v = client->_event( val = `CHECK_STEP` arg = `deliveryAddressStep` )
        )->a( n = `nextStep`  v = `deliveryTypeStep` ).

    delivery->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`    b = abap_true
        )->a( n = `layout`      v = `ResponsiveGridLayout`
        )->a( n = `labelSpanXL` v = `4`
        )->a( n = `labelSpanL`  v = `4`
        )->a( n = `labelSpanM`  v = `4`
        )->a( n = `labelSpanS`  v = `12`

        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text`     v = `Address`
                )->a( n = `labelFor` v = `deliveryAddressAddress`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `deliveryAddressAddress`
                )->a( n = `placeholder`    v = `Enter your street name and house number`
                )->a( n = `value`          v = client->_bind( del_address )
                )->a( n = `valueState`     v = client->_bind( s_state-del_address )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-del_address )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `DEL_ADDRESS` )
            )->tag( `Label`
                )->a( n = `text`     v = `City`
                )->a( n = `labelFor` v = `deliveryAddressCity`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `deliveryAddressCity`
                )->a( n = `placeholder`    v = `Enter your city`
                )->a( n = `value`          v = client->_bind( del_city )
                )->a( n = `valueState`     v = client->_bind( s_state-del_city )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-del_city )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `DEL_CITY` )
            )->tag( `Label`
                )->a( n = `text`     v = `Zip Code`
                )->a( n = `labelFor` v = `deliveryAddressZip`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `deliveryAddressZip`
                )->a( n = `placeholder`    v = `Enter your zip code`
                )->a( n = `value`          v = client->_bind( del_zip )
                )->a( n = `valueState`     v = client->_bind( s_state-del_zip )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-del_zip )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `DEL_ZIP` )
            )->tag( `Label`
                )->a( n = `text`     v = `Country`
                )->a( n = `labelFor` v = `deliveryAddressCountry`
                )->a( n = `required` b = abap_true
            )->tag( `Input`
                )->a( n = `id`             v = `deliveryAddressCountry`
                )->a( n = `placeholder`    v = `Enter your country`
                )->a( n = `value`          v = client->_bind( del_country )
                )->a( n = `valueState`     v = client->_bind( s_state-del_country )
                )->a( n = `valueStateText` v = client->_bind( s_state_text-del_country )
                )->a( n = `change`         v = client->_event( val = `CHECK_INPUT` arg = `DEL_COUNTRY` )
            )->tag( `Label`
                )->a( n = `text` v = `Note`
            )->tag( `TextArea`
                )->a( n = `id`          v = `deliveryAddressNote`
                )->a( n = `rows`        v = `8`
                )->a( n = `placeholder` v = `Additional comments (max 500 characters)`
                )->a( n = `value`       v = client->_bind( del_note ) ).

    " the original's deliveryTypeStep has no activate; the one here only
    " tells the backend the wizard is past the invoice step (invoice_passed)
    delivery_type = wizard->ele( `WizardStep`
        )->a( n = `id`       v = `deliveryTypeStep`
        )->a( n = `title`    v = `Delivery Type`
        )->a( n = `icon`     v = `sap-icon://insurance-car`
        )->a( n = `activate` v = client->_event( `INVOICE_PASSED` ) ).

    delivery_type->tag( `Text`
        )->a( n = `class` v = `sapUiSmallMarginBottom`
        )->a( n = `text`  v = `Standard delivery time is 5 workdays. During high-season sales, please allow one additional day. ` &&
                              `Express delivery is delivered within 36 hours. For express delivery on workdays, we charge a ` &&
                              `service fee of 5.49 EUR, for a express delivery on holidays, the service fee is 8,00 EUR. ` &&
                              `Express delivery is only available for inland deliveries. For deliveries abroud, please check ` &&
                              `the specific conditions.` ).

    delivery_type->ele( `HBox`
        )->a( n = `renderType`     v = `Bare`
        )->a( n = `alignItems`     v = `Center`
        )->a( n = `justifyContent` v = `Center`
        )->a( n = `width`          v = `100%`

        )->ele( `SegmentedButton`
            )->a( n = `id`          v = `deliveryType`
            )->a( n = `selectedKey` v = client->_bind( del_type )

            )->ele( `items`
                )->tag( `SegmentedButtonItem`
                    )->a( n = `key`  v = `Standard Delivery`
                    )->a( n = `text` v = `Standard`
                )->tag( `SegmentedButtonItem`
                    )->a( n = `id`   v = `expressDelivery`
                    )->a( n = `key`  v = `Express Delivery`
                    )->a( n = `text` v = `Express` ).

    page_summary( checkout ).

  ENDMETHOD.


  METHOD page_summary.

    " the summary page: one section per wizard step, each with the edit
    " button back into its step (_navBackToStep), and Submit / Cancel
    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA content TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA items TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `summaryPage`
        )->a( n = `backgroundDesign` v = `Solid`
        )->a( n = `showHeader`       b = abap_false ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Checkout`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Checkout Summary`
            )->a( n = `footerRole`   v = `Banner`
            )->a( n = `footerLabel`  v = `Checkout Footer` ).

    content = page->ele( `content` ).

    items = content->ele( `Panel` ).

    items->ele( `headerToolbar`
        )->ele( `Toolbar`
            )->a( n = `id` v = `toolbarProductList`

            )->tag( `Title`
                )->a( n = `id`         v = `checkoutItems`
                )->a( n = `text`       v = `Items`
                )->a( n = `level`      v = `H2`
                )->a( n = `titleStyle` v = `H4`
            )->tag( `ToolbarSpacer`
            )->tag( `Button`
                )->a( n = `id`      v = `backtoList`
                )->a( n = `icon`    v = `sap-icon://edit`
                )->a( n = `tooltip` v = `Back to Wizard`
                )->a( n = `type`    v = `Emphasized`
                )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `contentsStep` ) ).

    items->ele( `content`
        )->ele( `List`
            )->a( n = `id`         v = `summaryEntryList`
            )->a( n = `noDataText` v = `Your cart is empty`
            )->a( n = `items`      v = client->_bind( t_cart )

            )->ele( `items`
                )->ele( `ObjectListItem`
                    )->a( n = `intro`            v = `{QUANTITY} x`
                    )->a( n = `icon`             v = `{PICTUREURL}`
                    )->a( n = `title`            v = `{NAME}`
                    )->a( n = `number`           v = `{PRICE_TEXT}`
                    )->a( n = `numberUnit`       v = `EUR`
                    )->a( n = `iconDensityAware` b = abap_false

                    )->ele( `firstStatus`
                        )->tag( `ObjectStatus`
                            )->a( n = `text`  v = `{STATUS_TEXT}`
                            )->a( n = `state` v = `{STATUS_STATE}` ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `totalPriceTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarTotalPrice`

                )->tag( `ToolbarSpacer`
                )->tag( `Title`
                    )->a( n = `id`         v = `totalPriceTitle`
                    )->a( n = `level`      v = `H3`
                    )->a( n = `titleStyle` v = `H4`
                    )->a( n = `text`       v = client->_bind( cart_total ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `toolbarPaymentTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarPayment`

                )->tag( `Title`
                    )->a( n = `id`         v = `toolbarPaymentTitle`
                    )->a( n = `text`       v = `Payment Type`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToPaymentType`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `paymentTypeStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Selected Payment Type`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( pay_type ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `visible`        v = |\{= ${ client->_bind( pay_type ) }==='Credit Card' ? true : false\}|
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `creditCardPaymentTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarCreditCard`

                )->tag( `Title`
                    )->a( n = `id`         v = `creditCardPaymentTitle`
                    )->a( n = `text`       v = `Credit Card Payment`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToCreditCard`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `creditCardStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Cardholder's Name`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cc_name )
            )->tag( `Label`
                )->a( n = `text` v = `Card Number`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cc_number )
            )->tag( `Label`
                )->a( n = `text` v = `Security Code`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cc_code )
            )->tag( `Label`
                )->a( n = `text` v = `Expiration Date (MM/YYYY)`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cc_expire ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `visible`  v = |\{= ${ client->_bind( pay_type ) }==='Bank Transfer' ? true : false\}|
        )->a( n = `title`    v = `Bank Transfer`
        )->a( n = `editable` b = abap_false
        )->a( n = `layout`   v = `ResponsiveGridLayout`

        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text`   v = `Beneficiary Name`
                )->a( n = `design` v = `Bold`
            )->tag( `Text`
                )->a( n = `text` v = `Singapore Hardware e-Commerce LTD`
            )->tag( `Label`
                )->a( n = `text`   v = `Bank`
                )->a( n = `design` v = `Bold`
            )->tag( `Text`
                )->a( n = `text` v = `CITY BANK, SINGAPORE BRANCH`
            )->tag( `Label`
                )->a( n = `text`   v = `Account Number`
                )->a( n = `design` v = `Bold`
            )->tag( `Text`
                )->a( n = `text` v = `06110702027218` ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `visible`        v = |\{= ${ client->_bind( pay_type ) }==='Cash on Delivery' ? true : false\}|
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `cashOnDeliveryTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarCOD`

                )->tag( `Title`
                    )->a( n = `id`         v = `cashOnDeliveryTitle`
                    )->a( n = `text`       v = `Cash on Delivery`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToCashOnDelivery`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `cashOnDeliveryStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `First Name`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cod_firstname )
            )->tag( `Label`
                )->a( n = `text` v = `Last Name`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cod_lastname )
            )->tag( `Label`
                )->a( n = `text` v = `Phone Number`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cod_phone )
            )->tag( `Label`
                )->a( n = `text` v = `E-mail Address`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( cod_email ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `title`          v = ``
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `invoiceAddressTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarInvoice`

                )->tag( `Title`
                    )->a( n = `id`         v = `invoiceAddressTitle`
                    )->a( n = `text`       v = `Invoice Address`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToInvoiceAddress`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `invoiceStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Address`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inv_address )
            )->tag( `Label`
                )->a( n = `text` v = `City`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inv_city )
            )->tag( `Label`
                )->a( n = `text` v = `Zip Code`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inv_zip )
            )->tag( `Label`
                )->a( n = `text` v = `Country`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inv_country )
            )->tag( `Label`
                )->a( n = `text` v = `Note`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( inv_note ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `title`          v = ``
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `ariaLabelledBy` v = `deliveryTypeTitle`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbarShippping`

                )->tag( `Title`
                    )->a( n = `id`         v = `deliveryTypeTitle`
                    )->a( n = `text`       v = `Delivery Type`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToDeliveryType`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `deliveryTypeStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Selected Delivery Type`
            )->tag( `Text`
                )->a( n = `id`   v = `selectedDeliveryMethod`
                )->a( n = `text` v = client->_bind( del_type ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `visible`        v = |\{= ${ client->_bind( del_different ) }\}|
        )->a( n = `ariaLabelledBy` v = `shippingAddressTitle1`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbar5ShippingAddress`

                )->tag( `Title`
                    )->a( n = `id`         v = `shippingAddressTitle1`
                    )->a( n = `text`       v = `Shipping Address`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToDeliveryAddress`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `deliveryAddressStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Label`
                )->a( n = `text` v = `Address`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( del_address )
            )->tag( `Label`
                )->a( n = `text` v = `City`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( del_city )
            )->tag( `Label`
                )->a( n = `text` v = `Zip Code`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( del_zip )
            )->tag( `Label`
                )->a( n = `text` v = `Country`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( del_country )
            )->tag( `Label`
                )->a( n = `text` v = `Note`
            )->tag( `Text`
                )->a( n = `text` v = client->_bind( del_note ) ).

    content->ele( n = `SimpleForm` ns = `form`
        )->a( n = `editable`       b = abap_false
        )->a( n = `layout`         v = `ResponsiveGridLayout`
        )->a( n = `visible`        v = |\{= !${ client->_bind( del_different ) }\}|
        )->a( n = `ariaLabelledBy` v = `shippingAddressTitle2`

        )->ele( n = `toolbar` ns = `form`
            )->ele( `Toolbar`
                )->a( n = `id` v = `toolbar5SameAsInvoice`

                )->tag( `Title`
                    )->a( n = `id`         v = `shippingAddressTitle2`
                    )->a( n = `text`       v = `Shipping Address`
                    )->a( n = `level`      v = `H2`
                    )->a( n = `titleStyle` v = `H4`
                )->tag( `ToolbarSpacer`
                )->tag( `Button`
                    )->a( n = `id`      v = `backToDifferentDeliveryAddress`
                    )->a( n = `icon`    v = `sap-icon://edit`
                    )->a( n = `tooltip` v = `Back to Wizard`
                    )->a( n = `type`    v = `Emphasized`
                    )->a( n = `press`   v = client->_event( val = `EDIT_STEP` arg = `invoiceStep` )

            )->end(
        )->end(
        )->ele( n = `content` ns = `form`
            )->tag( `Text`
                )->a( n = `text` v = `Same as invoice address` ).

    page->ele( `footer`
        )->ele( `Bar`
            )->a( n = `id` v = `summaryFooterBar`

            )->ele( `contentRight`
                )->tag( `Button`
                    )->a( n = `id`    v = `submitOrder`
                    )->a( n = `type`  v = `Accept`
                    )->a( n = `text`  v = `Submit`
                    )->a( n = `press` v = client->_event( `WIZARD_SUBMIT` )
                )->tag( `Button`
                    )->a( n = `id`    v = `cancelOrder`
                    )->a( n = `type`  v = `Reject`
                    )->a( n = `text`  v = `Cancel`
                    )->a( n = `press` v = client->_event( `WIZARD_CANCEL` ) ).

  ENDMETHOD.


  METHOD page_order_completed.

    DATA page TYPE REF TO /z2ui5/cl_ui5_view_builder.
    page = parent->ele( `Page`
        )->a( n = `id`               v = `orderCompletedPage`
        )->a( n = `title`            v = `Order Completed`
        )->a( n = `backgroundDesign` v = `Solid`
        )->a( n = `class`            v = `sapUiContentPadding` ).

    page->ele( `landmarkInfo`
        )->tag( `PageAccessibleLandmarkInfo`
            )->a( n = `rootRole`     v = `Region`
            )->a( n = `rootLabel`    v = `Order Completed`
            )->a( n = `contentRole`  v = `Main`
            )->a( n = `contentLabel` v = `Order Completed Message`
            )->a( n = `headerRole`   v = `Region`
            )->a( n = `headerLabel`  v = `Order Completed Title`
            )->a( n = `footerRole`   v = `Region`
            )->a( n = `footerLabel`  v = `Order Completed Footer` ).

    page->ele( `content`
        )->tag( `FormattedText`
            )->a( n = `htmlText` v = `<h3>Thank you for your order!</h3><p><strong>Your order number: 20171941</strong></p>` &&
                                     `<p>You will receive an e-mail confirmation shortly.</p>` &&
                                     `<p>When the shipment is ready, you will also get an e-mail notification.</p>` &&
                                     `<p>Want to stay informed?</p><p>Please subscribe to our monthly newsletter. ` &&
                                     `Send a mail to <em><a href="mailto:newsletter@openui5isgreat.corp">newsletter@openui5isgreat.corp</a></em>.</p>` ).

    page->ele( `footer`
        )->ele( `Bar`
            )->ele( `contentRight`
                )->tag( `Button`
                    )->a( n = `id`    v = `returnToShopButton`
                    )->a( n = `type`  v = `Emphasized`
                    )->a( n = `text`  v = `Return to Shop`
                    )->a( n = `press` v = client->_event( `RETURN_TO_SHOP` ) ).

  ENDMETHOD.


  METHOD on_event.

    " the browser's cart wins over what this app instance holds, exactly as
    " the original's model does - the storage IS the model there. It is
    " restored HERE, for every event, not in the CART_LOADED handler alone:
    " the Storage control writes what it read into the bound value, and that
    " value travels with whichever event leaves the browser next. At startup
    " that is a race - the FCL's STATE_CHANGE and CART_LOADED both fire while
    " the initial view renders, both queue (check_queue_last), and the queue
    " keeps the LAST one. When STATE_CHANGE won, the cart arrived with it,
    " nobody read it, and the control - now holding the same value as the
    " model - never fired again: the cart was gone after a reload, now and
    " then (e2e: nightly 2026-12-04, samples-controls#321). A value that
    " differs from the mirror is a read nobody has handled yet
    DATA temp21 TYPE ty_s_store.
    CLEAR temp21.
    temp21-cart = t_cart.
    temp21-saved = t_saved.
    IF s_storage-value <> temp21.
      cart_restore( ).
    ENDIF.

    " three dispatchers, one per area of the original's controllers - each
    " answers whether the event was its own
    IF on_event_shop( ) = abap_false AND on_event_cart( ) = abap_false.
      on_event_checkout( ).
    ENDIF.

  ENDMETHOD.


  METHOD on_event_shop.
        DATA temp4 TYPE xsdboolean.
        DATA temp22 TYPE string_table.
        DATA temp24 TYPE string_table.
          FIELD-SYMBOLS <temp26> LIKE LINE OF t_history.
          DATA temp27 LIKE sy-tabix.
        DATA cart_visible TYPE abap_bool.
        DATA temp5 TYPE xsdboolean.
        DATA temp28 TYPE string.
        DATA compare_id TYPE string.
        DATA temp29 TYPE string.
        DATA temp2 TYPE string.
        DATA temp30 TYPE string.
        DATA pressed TYPE abap_bool.
        DATA temp6 TYPE xsdboolean.
        DATA temp31 TYPE string.
            DATA temp32 TYPE string.
            DATA temp33 TYPE string.
            DATA temp34 TYPE string.
        DATA add_id TYPE string.
        DATA temp35 TYPE string.
        DATA temp36 TYPE i.
        DATA temp37 TYPE i.
        DATA temp3 TYPE i.
        DATA temp1 TYPE i.

    result = abap_true.

    CASE client->get_event( ).

      WHEN `CART_LOADED`.
        " the browser had a cart under the key; on_event( ) has restored it
        " already, as it does for whichever event carries the read
        RETURN.

      WHEN `STATE_CHANGE`.
        " BaseController.onStateChange: one column means a small screen; with
        " room for more, a OneColumn layout goes back to two columns
        temp4 = boolc( client->get_event_arg( ) = `1` ).
        small_screen = temp4.
        IF small_screen = abap_false AND client->get_event_arg( 2 ) = `OneColumn`.
          set_layout( `Two` ).
        ENDIF.

      WHEN `CAROUSEL_TICK`.
        " the START_TIMER of main( ) ran out: the carousel's next( ) and
        " nothing else - no view_display( ), so the tick re-renders nothing,
        " and main( ) arms the next one
        CLEAR temp22.
        INSERT `welcomeCarousel` INTO TABLE temp22.
        INSERT `next` INTO TABLE temp22.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp22 ).

      WHEN `AVATAR`.
        " BaseController.onAvatarPress: a MessageToast and nothing else -
        " there is no login behind it
        client->message_toast_display( `You are now successfully logged in` ).

      WHEN `SEARCH`.
        search_term = client->get_event_arg( ).
        search_refresh( ).

      WHEN `SEARCH_REFRESH`.
        " Home.onRefresh: the search once more, then the pull-down closes
        search_refresh( ).
        CLEAR temp24.
        INSERT `pullToRefresh` INTO TABLE temp24.
        INSERT `hide` INTO TABLE temp24.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp24 ).

      WHEN `HOME`.
        route_to( `home` ).

      WHEN `SHOW_CATEGORIES` OR `BACK_CATEGORIES`.
        " Welcome.onShowCategories and Category.onBack
        route_to( `categories` ).

      WHEN `BACK`.
        " BaseController.onBack: the route before this one, or home
        IF t_history IS INITIAL.
          route_to( `home` ).
        ELSE.
          temp27 = sy-tabix.
          READ TABLE t_history INDEX lines( t_history ) ASSIGNING <temp26>.
          sy-tabix = temp27.
          IF sy-subrc <> 0.
            ASSERT 1 = 0.
          ENDIF.
          s_route = <temp26>.
          DELETE t_history INDEX lines( t_history ).
          route_apply( ).
        ENDIF.

      WHEN `CATEGORY`.
        route_to( name = `category` category = client->get_event_arg( ) ).

      WHEN `PRODUCT` OR `PRODUCT_SELECT`.
        " a search result (Home._showProduct) or a welcome tile
        " (Welcome.onSelectProduct): the product's route, which shows its
        " category in the begin column and the product in the mid column
        product_route( client->get_event_arg( ) ).

      WHEN `CATEGORY_PRODUCT`.
        " Category.onProductDetails: two columns - or three, if the cart was
        " open, which the productCart route then opens again
        temp5 = boolc( layout CP `Three*` ).
        cart_visible = temp5.
        set_layout( `Two` ).
        IF cart_visible = abap_true.
          temp28 = `productCart`.
        ELSE.
          temp28 = `product`.
        ENDIF.
        product_route( productid = client->get_event_arg( )
                       name      = temp28 ).

      WHEN `COMPARE`.
        " Category.compareProducts: the first product compared stays item 1,
        " the one chosen now becomes item 2
        compare_id = client->get_event_arg( ).
        IF cmp_item1 IS NOT INITIAL.
          temp29 = cmp_item1.
        ELSE.
          temp29 = compare_id.
        ENDIF.
        IF cmp_item1 IS NOT INITIAL AND cmp_item1 <> compare_id.
          temp2 = compare_id.
        ELSE.
          temp2 = cmp_item2.
        ENDIF.
        route_to( name     = `comparison`
                  category = category_of( compare_id )
                  item1    = temp29
                  item2    = temp2 ).

      WHEN `CMP_REMOVE`.
        " Comparison.onRemoveComparison: the other product stays, as item 1
        IF client->get_event_arg( ) = `1`.
          temp30 = cmp_item2.
        ELSE.
          temp30 = cmp_item1.
        ENDIF.
        route_to( name     = `comparison`
                  category = cmp_category
                  item1    = temp30 ).

      WHEN `TOGGLE_CART`.
        " onToggleCart of Welcome, Product and Comparison. The ToggleButton's
        " new state is the opposite of the layout its `pressed` is derived from
        temp6 = boolc( layout NP `ThreeColumns*` ).
        pressed = temp6.
        IF pressed = abap_true.
          temp31 = `Three`.
        ELSE.
          temp31 = `Two`.
        ENDIF.
        set_layout( temp31 ).
        CASE client->get_event_arg( ).
          WHEN `welcome`.
            IF pressed = abap_true.
              temp32 = `cart`.
            ELSE.
              temp32 = `home`.
            ENDIF.
            route_to( temp32 ).
          WHEN `product`.
            IF pressed = abap_true.
              temp33 = `productCart`.
            ELSE.
              temp33 = `product`.
            ENDIF.
            route_to( name     = temp33
                      category = s_prod-category
                      product  = s_prod-productid ).
          WHEN OTHERS.
            IF pressed = abap_true.
              temp34 = `comparisonCart`.
            ELSE.
              temp34 = `comparison`.
            ENDIF.
            route_to( name     = temp34
                      category = cmp_category
                      item1    = cmp_item1
                      item2    = cmp_item2 ).
        ENDCASE.

      WHEN `ADD_TO_CART`.
        " the product page's footer button adds the product it shows and sends
        " nothing, a welcome tile sends its row's id - the split the original
        " has between BaseController.onAddToCart and Welcome.onAddToCart
        add_id = client->get_event_arg( ).
        IF add_id IS INITIAL.
          add_id = s_prod-productid.
        ENDIF.
        cart_add_request( add_id ).

      WHEN `CMP_ADD_TO_CART`.
        IF client->get_event_arg( ) = `1`.
          temp35 = s_cmp1-productid.
        ELSE.
          temp35 = s_cmp2-productid.
        ENDIF.
        cart_add_request( temp35 ).

      WHEN `OUT_OF_STOCK_CLOSED`.
        " the onClose of the original's confirmation box: only OK orders
        IF client->get_event_arg( ) = `OK`.
          cart_add( add_pending ).
        ENDIF.
        CLEAR add_pending.

      WHEN `FILTER_CONFIRM`.
        " Category.handleConfirm: the slider values become the previous ones,
        " then _applyFilter
        flt_low_prev  = flt_low.
        flt_high_prev = flt_high.
        filter_confirm( ).

      WHEN `FILTER_CANCEL`.
        " handleCancel: the slider goes back to the last confirmed values
        flt_low         = flt_low_prev.
        flt_high        = flt_high_prev.
        IF flt_low_prev > 0 OR flt_high_prev <> 5000.
          temp36 = 1.
        ELSE.
          temp36 = 0.
        ENDIF.
        flt_price_count = temp36.

      WHEN `FILTER_CHANGE`.
        " handleChange: the Price item counts as a filter once the range is
        " narrower than the slider
        temp37 = client->get_event_arg( ).
        temp3 = client->get_event_arg( 2 ).
        IF temp37 <> 0
OR temp3 <> 5000.
          temp1 = 1.
        ELSE.
          temp1 = 0.
        ENDIF.
        flt_price_count = temp1.

      WHEN `FILTER_RESET`.
        " handleResetFilters - the dialog clears its own items
        flt_low         = 0.
        flt_high        = 5000.
        flt_price_count = 0.

      WHEN OTHERS.
        result = abap_false.

    ENDCASE.

  ENDMETHOD.


  METHOD on_event_cart.
        DATA saved_id TYPE string.
        DATA temp38 LIKE sy-subrc.
          DATA temp39 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
          DATA temp40 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
        DATA back_id TYPE string.
        DATA temp41 LIKE sy-subrc.
          DATA temp42 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
          DATA temp43 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
        DATA temp44 TYPE string_table.

    result = abap_true.

    CASE client->get_event( ).

      WHEN `EDIT_TOGGLE`.
        cart_edit_toggle( ).

      WHEN `SAVE_LATER`.
        " Cart._changeList: into the saved list - unless it is there already -
        " and out of the cart
        saved_id = client->get_event_arg( ).
        READ TABLE t_saved WITH KEY productid = saved_id TRANSPORTING NO FIELDS.
        temp38 = sy-subrc.
        IF NOT temp38 = 0.
          CLEAR temp39.
          READ TABLE t_cart INTO temp40 WITH KEY productid = saved_id.
          IF sy-subrc = 0.
            temp39 = temp40.
          ENDIF.
          INSERT temp39 INTO TABLE t_saved.
        ENDIF.
        DELETE t_cart WHERE productid = saved_id.
        cart_refresh( ).

      WHEN `ADD_BACK`.
        " onAddBackToBasket: the same move the other way, quantity and all
        back_id = client->get_event_arg( ).
        READ TABLE t_cart WITH KEY productid = back_id TRANSPORTING NO FIELDS.
        temp41 = sy-subrc.
        IF NOT temp41 = 0.
          CLEAR temp42.
          READ TABLE t_saved INTO temp43 WITH KEY productid = back_id.
          IF sy-subrc = 0.
            temp42 = temp43.
          ENDIF.
          INSERT temp42 INTO TABLE t_cart.
        ENDIF.
        DELETE t_saved WHERE productid = back_id.
        cart_refresh( ).

      WHEN `CART_DELETE`.
        " _deleteProduct: every removal is confirmed first
        delete_list    = client->get_event_arg( ).
        delete_pending = client->get_event_arg( 2 ).
        CLEAR temp44.
        INSERT `DELETE` INTO TABLE temp44.
        INSERT `CANCEL` INTO TABLE temp44.
        client->message_box_display( text    = `Do you want to remove this entry from your cart?`
                                     type    = `show`
                                     title   = `Confirmation`
                                     actions = temp44
                                     onclose = `CART_DELETE_CLOSED` ).

      WHEN `CART_DELETE_CLOSED`.
        IF client->get_event_arg( ) = `DELETE`.
          cart_delete( ).
        ENDIF.
        CLEAR: delete_pending, delete_list.

      WHEN `CART_SELECT`.
        cart_show_product( client->get_event_arg( ) ).

      WHEN `CART_PRESS`.
        " _showProduct on a phone: the cart closes
        set_layout( `Two` ).
        product_route( client->get_event_arg( ) ).

      WHEN `PROCEED`.
        route_to( `checkout` ).

      WHEN OTHERS.
        result = abap_false.

    ENDCASE.

  ENDMETHOD.


  METHOD on_event_checkout.
          DATA temp46 TYPE string_table.
          DATA temp48 TYPE string_table.
          DATA temp50 TYPE string_table.
          DATA temp52 TYPE string_table.
        DATA temp54 TYPE string_table.
        DATA temp56 TYPE string_table.
          DATA temp58 TYPE /z2ui5/cl_smpc_demo_004=>ty_t_entry.
          DATA temp59 TYPE string.

    result = abap_true.

    CASE client->get_event( ).

      WHEN `RETURN_TO_SHOP`.
        " onReturnToShopButtonPress of Checkout and OrderCompleted
        set_layout( `Two` ).
        route_to( `home` ).

      WHEN `PAY_TYPE`.
        " setPaymentMethod -> _setDiscardableProperty: once the wizard is past
        " the payment step, a new payment type throws that progress away, so
        " the user is asked first. Before that it simply becomes the branch
        IF payment_passed = abap_true.
          CLEAR temp46.
          INSERT `YES` INTO TABLE temp46.
          INSERT `NO` INTO TABLE temp46.
          client->message_box_display( text    = `Are you sure you want to change the payment type? This will discard your progress.`
                                       type    = `warning`
                                       actions = temp46
                                       onclose = `PAY_TYPE_DECIDE` ).
        ELSE.
          pay_type_apply( ).
        ENDIF.

      WHEN `PAY_TYPE_DECIDE`.
        IF client->get_event_arg( ) = `YES`.
          CLEAR temp48.
          INSERT `shoppingCartWizard` INTO TABLE temp48.
          INSERT `discardProgress` INTO TABLE temp48.
          INSERT `paymentTypeStep` INTO TABLE temp48.
          client->follow_up_action( val   = client->cs_event-control_by_id
                                    t_arg = temp48 ).
          payment_passed = abap_false.
          invoice_passed = abap_false.
          pay_type_apply( ).
        ELSE.
          " NO keeps the progress, and the SegmentedButton shows the old
          " payment type again through its bound selectedKey
          pay_type = pay_type_prev.
        ENDIF.

      WHEN `PAYMENT_PASSED`.
        " the bank transfer step has no inputs to check - it only moves the
        " progress past the payment step
        payment_passed = abap_true.

      WHEN `DELIVERY_DIFFERENT`.
        " setDifferentDeliveryAddress - the same question once the wizard is
        " past the invoice step
        IF invoice_passed = abap_true.
          CLEAR temp50.
          INSERT `YES` INTO TABLE temp50.
          INSERT `NO` INTO TABLE temp50.
          client->message_box_display( text    = `Are you sure you want to change the shipping address? This will discard your progress`
                                       type    = `warning`
                                       actions = temp50
                                       onclose = `DELIVERY_DECIDE` ).
        ELSE.
          delivery_apply( ).
        ENDIF.

      WHEN `DELIVERY_DECIDE`.
        IF client->get_event_arg( ) = `YES`.
          CLEAR temp52.
          INSERT `shoppingCartWizard` INTO TABLE temp52.
          INSERT `discardProgress` INTO TABLE temp52.
          INSERT `invoiceStep` INTO TABLE temp52.
          client->follow_up_action( val   = client->cs_event-control_by_id
                                    t_arg = temp52 ).
          invoice_passed = abap_false.
          delivery_apply( ).
        ELSE.
          del_different = del_prev.
        ENDIF.

      WHEN `INVOICE_PASSED`.
        payment_passed = abap_true.
        invoice_passed = abap_true.

      WHEN `CHECK_INPUT`.
        " the change handlers of the original (checkCreditCardStep & co.):
        " the changed field shows what its type says about it - the original's
        " handleValidation - and the steps are decided again
        input_check( client->get_event_arg( ) ).
        steps_check( ).

      WHEN `CHECK_STEP`.
        " onCheckStepActivation: the messages go (_clearMessages), then the
        " step just opened is decided without marking a field, as
        " _checkInputFields only asks the types. Every step that sends it lies
        " behind the payment step, the delivery address behind the invoice
        payment_passed = abap_true.
        IF client->get_event_arg( ) = `deliveryAddressStep`.
          invoice_passed = abap_true.
        ENDIF.
        messages_clear( ).
        steps_check( ).

      WHEN `WIZARD_COMPLETE`.
        " checkCompleted: no summary while the message model holds a message
        IF t_messages IS NOT INITIAL.
          client->message_box_display( text = `One or more fields contain invalid information` type = `error` ).
        ELSE.
          nav_to( nav = `wizardNavContainer` page = `summaryPage` ).
        ENDIF.

      WHEN `EDIT_STEP`.
        wizard_to_step( client->get_event_arg( ) ).

      WHEN `WIZARD_SUBMIT`.
        CLEAR temp54.
        INSERT `YES` INTO TABLE temp54.
        INSERT `NO` INTO TABLE temp54.
        client->message_box_display( text    = `Are you sure you want to submit your order?`
                                     type    = `confirm`
                                     actions = temp54
                                     onclose = `WIZARD_SUBMIT_CLOSED` ).

      WHEN `WIZARD_CANCEL`.
        CLEAR temp56.
        INSERT `YES` INTO TABLE temp56.
        INSERT `NO` INTO TABLE temp56.
        client->message_box_display( text    = `Are you sure you want to cancel your order?`
                                     type    = `warning`
                                     actions = temp56
                                     onclose = `WIZARD_CANCEL_CLOSED` ).

      WHEN `WIZARD_SUBMIT_CLOSED` OR `WIZARD_CANCEL_CLOSED`.
        " _handleSubmitOrCancel: YES resets the wizard, empties the cart - the
        " saved-for-later list stays - and goes on to the order confirmation or
        " home. The original posts nothing either
        IF client->get_event_arg( ) = `YES`.
          wizard_reset( ).
          CLEAR temp58.
          t_cart = temp58.
          cart_refresh( ).
          IF client->get_event( ) = `WIZARD_SUBMIT_CLOSED`.
            temp59 = `ordercompleted`.
          ELSE.
            temp59 = `home`.
          ENDIF.
          route_to( temp59 ).
        ENDIF.

      WHEN OTHERS.
        result = abap_false.

    ENDCASE.

  ENDMETHOD.


  METHOD route_to.

    " router.navTo( ): what was on show goes onto the history the Back
    " buttons walk, then the new route is displayed
    IF s_route-name IS NOT INITIAL.
      INSERT s_route INTO TABLE t_history.
    ENDIF.
    CLEAR s_route.
    s_route-name = name.
    s_route-category = category.
    s_route-product = product.
    s_route-item1 = item1.
    s_route-item2 = item2.
    route_apply( ).

  ENDMETHOD.


  METHOD route_apply.
        DATA temp60 TYPE string.
        DATA temp61 TYPE string_table.

    " the targets of each route of manifest.json, column by column, and what
    " the controllers' route-matched handlers load for them
    CASE s_route-name.
      WHEN `category`.
        category_load( s_route-category ).
        nav_to( nav = `nav-begin` page = `page-category` ).
        nav_to( nav = `nav-mid`   page = `page-welcome` ).
      WHEN `product` OR `productCart`.
        category_load( category = s_route-category productid = s_route-product ).
        nav_to( nav = `nav-begin` page = `page-category` ).
        product_show( s_route-product ).
      WHEN `comparison` OR `comparisonCart`.
        " Category._loadSuppliers clears the comparison model, and
        " Comparison._onRoutePatternMatched fills it again from the route
        category_load( s_route-category ).
        cmp_category = s_route-category.
        cmp_item1    = s_route-item1.
        cmp_item2    = s_route-item2.
        nav_to( nav = `nav-begin` page = `page-category` ).
        comparison_show( ).
      WHEN `checkout`.
        nav_to( nav = `nav-begin` page = `wizardNavContainer` ).
      WHEN `ordercompleted`.
        nav_to( nav = `nav-begin` page = `orderCompletedPage` ).
      WHEN OTHERS.
        " home, categories and cart
        nav_to( nav = `nav-begin` page = `page-home` ).
        nav_to( nav = `nav-mid`   page = `page-welcome` ).
    ENDCASE.

    " the layouts the route-matched handlers set
    CASE s_route-name.
      WHEN `home`.
        " Welcome._onRouteMatched
        set_layout( `Two` ).
      WHEN `categories`.
        " Home._onRouteMatched
        IF small_screen = abap_true.
          set_layout( `One` ).
        ENDIF.
      WHEN `category`.
        " Category._loadCategories
        IF small_screen = abap_true.
          temp60 = `One`.
        ELSE.
          temp60 = `Two`.
        ENDIF.
        set_layout( temp60 ).
      WHEN `checkout`.
        " the checkout route's handler in Checkout.onInit
        set_layout( `One` ).
      WHEN `cart` OR `productCart` OR `comparisonCart`.
        " Cart._routePatternMatched: three columns, and no row selected
        nav_to( nav = `nav-end` page = `page-cart` ).
        set_layout( `Three` ).
        CLEAR temp61.
        INSERT `entryList` INTO TABLE temp61.
        INSERT `removeSelections` INTO TABLE temp61.
        client->follow_up_action( val   = client->cs_event-control_by_id
                                  t_arg = temp61 ).
    ENDCASE.

  ENDMETHOD.


  METHOD set_layout.

    " BaseController._setLayout
    DATA temp63 TYPE string.
    IF columns = `One`.
      temp63 = ``.
    ELSE.
      temp63 = `sMidExpanded`.
    ENDIF.
    layout = |{ columns }Column{ temp63 }|.

  ENDMETHOD.


  METHOD nav_to.
    DATA temp64 TYPE string_table.

    " a NavContainer page switch: no round-trip when it is wired to a
    " control, one when the backend decides which page comes next - as here,
    " where the page depends on what the event did
    CASE nav.
      WHEN `nav-begin`.
        page_begin = page.
      WHEN `nav-mid`.
        page_mid = page.
      WHEN `nav-end`.
        page_end = page.
      WHEN OTHERS.
        page_wizard = page.
    ENDCASE.

    CLEAR temp64.
    INSERT nav INTO TABLE temp64.
    INSERT `to` INTO TABLE temp64.
    INSERT page INTO TABLE temp64.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp64 ).

  ENDMETHOD.


  METHOD category_load.

    " Category._loadCategories and _loadSuppliers: the category and its
    " products, the product of a product route selected (fnDataReceived), and
    " the comparison model cleared (_clearComparison)
    DATA temp66 TYPE string.
    DATA temp67 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_category.
    CLEAR temp66.
    READ TABLE t_categories INTO temp67 WITH KEY category = category.
    IF sy-subrc = 0.
      temp66 = temp67-categoryname.
    ENDIF.
    category_name = temp66.
    category_rows( category = category productid = productid ).
    CLEAR: cmp_category, cmp_item1, cmp_item2.

  ENDMETHOD.


  METHOD category_rows.

    " the list binding of the category's Products, sorted by Name - with the
    " filter of the dialog still on it
    DATA temp68 TYPE /z2ui5/cl_smpc_demo_004=>ty_t_row.
    DATA product LIKE LINE OF t_all.
        DATA row TYPE /z2ui5/cl_smpc_demo_004=>ty_s_row.
        DATA temp7 TYPE xsdboolean.
    CLEAR temp68.
    t_category = temp68.
    LOOP AT t_all INTO product WHERE category = category.
      IF filter_match( product ) = abap_true.
        row = row_of( product ).
        temp7 = boolc( product-productid = productid ).
        row-selected = temp7.
        INSERT row INTO TABLE t_category.
      ENDIF.
    ENDLOOP.
    SORT t_category BY name AS TEXT.

  ENDMETHOD.


  METHOD filter_match.
    DATA temp69 LIKE sy-subrc.
    DATA temp4 LIKE sy-subrc.
      DATA temp71 TYPE ty_amount.
      DATA price LIKE temp71.

    " _applyFilter's Filter objects: OR inside a group, AND across groups,
    " the price BT the slider's range
    result = abap_true.
    IF flt_status IS NOT INITIAL.
      READ TABLE flt_status WITH KEY table_line = product-status TRANSPORTING NO FIELDS.
      temp69 = sy-subrc.
    ENDIF.
    READ TABLE flt_supplier WITH KEY table_line = product-suppliername TRANSPORTING NO FIELDS.
    temp4 = sy-subrc.
    IF flt_status IS NOT INITIAL AND NOT temp69 = 0.
      result = abap_false.
    ELSEIF flt_supplier IS NOT INITIAL AND NOT temp4 = 0.
      result = abap_false.
    ELSEIF flt_price = abap_true.
      temp71 = product-price.
      price = temp71.
      IF price < flt_low_prev OR price > flt_high_prev.
        result = abap_false.
      ENDIF.
    ENDIF.

  ENDMETHOD.


  METHOD filter_confirm.

    " _applyFilter: the selected items become the list's filter, and the info
    " toolbar names the groups that filter - the compound keys in the
    " dialog's order, the price range last
    DATA keys TYPE string_table.

    DATA temp72 TYPE string_table.
    DATA temp73 TYPE string_table.
    DATA supplier LIKE LINE OF t_suppliers.
    DATA temp8 TYPE xsdboolean.
    DATA temp74 TYPE string.
    DATA temp75 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_row.
      DATA temp76 LIKE LINE OF keys.
    DATA temp9 TYPE xsdboolean.
    DATA temp77 TYPE string.
    CLEAR temp72.
    flt_status = temp72.
    IF flt_available = abap_true.
      INSERT `A` INTO TABLE flt_status.
    ENDIF.
    IF flt_out_of_stock = abap_true.
      INSERT `O` INTO TABLE flt_status.
    ENDIF.
    IF flt_discontinued = abap_true.
      INSERT `D` INTO TABLE flt_status.
    ENDIF.
    CLEAR temp73.
    flt_supplier = temp73.
    LOOP AT t_suppliers INTO supplier WHERE selected = abap_true.
      INSERT supplier-suppliername INTO TABLE flt_supplier.
    ENDLOOP.
    temp8 = boolc( flt_low <> 0 OR flt_high <> 5000 ).
    flt_price = temp8.

    CLEAR temp74.
    READ TABLE t_category INTO temp75 WITH KEY selected = abap_true.
    IF sy-subrc = 0.
      temp74 = temp75-productid.
    ENDIF.
    category_rows( category  = s_route-category
                   productid = temp74 ).

    IF flt_status IS NOT INITIAL.
      INSERT `Availability` INTO TABLE keys.
    ENDIF.
    IF flt_supplier IS NOT INITIAL.
      INSERT `Supplier` INTO TABLE keys.
    ENDIF.
    IF flt_price = abap_true.
      temp76 = |Price ({ flt_low_prev } - { flt_high_prev } EUR)|.
      INSERT temp76 INTO TABLE keys.
    ENDIF.
    temp9 = boolc( keys IS NOT INITIAL ).
    info_visible = temp9.
    IF keys IS NOT INITIAL.
      temp77 = |Filtered by { concat_lines_of( table = keys sep = `, ` ) }|.
    ELSE.
      CLEAR temp77.
    ENDIF.
    info_text    = temp77.

  ENDMETHOD.


  METHOD search_refresh.

    " Home._search: the result list IS the search and shows instead of the
    " categories while the field holds a text. The original filters with
    " Contains on Name, which the mock server answers with a case-sensitive
    " substringof - so does find( ) here
    DATA temp78 TYPE /z2ui5/cl_smpc_demo_004=>ty_t_row.
      DATA found LIKE LINE OF t_all.
    DATA temp10 TYPE xsdboolean.
    CLEAR temp78.
    t_search = temp78.
    IF search_term IS NOT INITIAL.
      LOOP AT t_all INTO found.
        IF find( val = found-name sub = search_term ) >= 0.
          INSERT row_of( found ) INTO TABLE t_search.
        ENDIF.
      ENDLOOP.
      " the productList of the original sorts by Name
      SORT t_search BY name AS TEXT.
    ENDIF.
    temp10 = boolc( search_term IS NOT INITIAL ).
    search_visible = temp10.

  ENDMETHOD.


  METHOD product_route.

    route_to( name = name category = category_of( productid ) product = productid ).

  ENDMETHOD.


  METHOD category_of.

    DATA temp79 TYPE string.
    DATA temp80 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_product.
    CLEAR temp79.
    READ TABLE t_all INTO temp80 WITH KEY productid = productid.
    IF sy-subrc = 0.
      temp79 = temp80-category.
    ENDIF.
    result = temp79.

  ENDMETHOD.


  METHOD product_show.

    " the product view's element binding
    s_prod = detail_of( productid ).
    nav_to( nav = `nav-mid` page = `page-product` ).

  ENDMETHOD.


  METHOD detail_of.

    FIELD-SYMBOLS <product> TYPE /z2ui5/cl_smpc_demo_004=>ty_s_product.
    READ TABLE t_all WITH KEY productid = productid ASSIGNING <product>.
    IF <product> IS NOT ASSIGNED.
      " enum-typed: an empty state is rejected outright
      result-status_state = `None`.
      RETURN.
    ENDIF.

    CLEAR result.
    result-productid = <product>-productid.
    result-category = <product>-category.
    result-name = <product>-name.
    result-suppliername = <product>-suppliername.
    result-shortdescription = <product>-shortdescription.
    result-price_text = price_text( <product>-price ).
    result-pictureurl = picture_url( <product>-pictureurl ).
    result-status_text = status_text( <product>-status ).
    result-status_state = status_state( <product>-status ).
    result-weight_text = |{ <product>-weight } { <product>-weightunit }|.
    result-measures_text = |{ <product>-dimensionwidth } , { <product>-dimensiondepth } , | &&
|{ <product>-dimensionheight } |.

  ENDMETHOD.


  METHOD comparison_show.
    DATA temp11 TYPE xsdboolean.
    DATA temp12 TYPE xsdboolean.
    DATA temp13 TYPE xsdboolean.

    " Comparison._onRoutePatternMatched: a panel per product of the route,
    " the placeholder while one of the two is missing
    s_cmp1       = detail_of( cmp_item1 ).
    s_cmp2       = detail_of( cmp_item2 ).
    temp11 = boolc( cmp_item1 IS NOT INITIAL ).
    cmp1_visible = temp11.
    temp12 = boolc( cmp_item2 IS NOT INITIAL ).
    cmp2_visible = temp12.
    temp13 = boolc( cmp_item1 IS INITIAL OR cmp_item2 IS INITIAL ).
    cmp_placeholder = temp13.
    nav_to( nav = `nav-mid` page = `page-comparison` ).

  ENDMETHOD.


  METHOD cart_add_request.

    " cart.addToCart of the original: the product's status decides before
    " anything is added - a discontinued product cannot be ordered, an
    " out-of-stock one only after the user confirms it
    FIELD-SYMBOLS <product> TYPE /z2ui5/cl_smpc_demo_004=>ty_s_product.
        DATA temp81 TYPE string_table.
        DATA temp83 TYPE string_table.
    READ TABLE t_all WITH KEY productid = productid ASSIGNING <product>.
    IF <product> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    CASE <product>-status.
      WHEN `D`.
        " MessageBox.show with icon ERROR and CLOSE - its title option is
        " spelled `titles` there, so the box opens without a title. The
        " global call takes the option object 1:1, where message_box_display
        " would add the type's own title
        CLEAR temp81.
        INSERT `MESSAGE_BOX` INTO TABLE temp81.
        INSERT `show` INTO TABLE temp81.
        INSERT `This product has been discontinued and cannot be ordered anymore` INTO TABLE temp81.
        INSERT `{"icon":"ERROR","actions":["CLOSE"]}` INTO TABLE temp81.
        client->follow_up_action( val   = client->cs_event-control_global
                                  t_arg = temp81 ).
      WHEN `O`.
        add_pending = productid.
        CLEAR temp83.
        INSERT `OK` INTO TABLE temp83.
        INSERT `CANCEL` INTO TABLE temp83.
        client->message_box_display( text    = `This product is currently out of stock, but you can order it. ` &&
                                               `It will be shipped as soon as it's available again`
                                     type    = `confirm`
                                     title   = `Confirmation`
                                     actions = temp83
                                     onclose = `OUT_OF_STOCK_CLOSED` ).
      WHEN OTHERS.
        cart_add( productid ).
    ENDCASE.

  ENDMETHOD.


  METHOD cart_add.

    " cart._updateCartItem: a new entry with quantity 1, or one more of it
    DATA entry TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
    FIELD-SYMBOLS <entry> TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
    entry = entry_of( productid ).
    IF entry-productid IS INITIAL.
      RETURN.
    ENDIF.

    READ TABLE t_cart WITH KEY productid = productid ASSIGNING <entry>.
    IF <entry> IS ASSIGNED.
      <entry>-quantity = <entry>-quantity + 1.
    ELSE.
      entry-quantity = 1.
      INSERT entry INTO TABLE t_cart.
    ENDIF.

    cart_refresh( ).
    client->message_toast_display( |Product "{ entry-name }" added to your shopping cart| ).

  ENDMETHOD.


  METHOD cart_delete.

    " the DELETE of _deleteProduct's confirmation: out of the list it was
    " deleted from, and a toast naming it
    DATA temp85 TYPE string.
    DATA temp86 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
    DATA temp5 TYPE string.
    DATA temp6 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
    DATA temp2 TYPE string.
    DATA name LIKE temp2.
    CLEAR temp85.
    READ TABLE t_cart INTO temp86 WITH KEY productid = delete_pending.
    IF sy-subrc = 0.
      temp85 = temp86-name.
    ENDIF.
    CLEAR temp5.
    READ TABLE t_saved INTO temp6 WITH KEY productid = delete_pending.
    IF sy-subrc = 0.
      temp5 = temp6-name.
    ENDIF.
    IF delete_list = `entryList`.
      temp2 = temp85.
    ELSE.
      temp2 = temp5.
    ENDIF.
    name = temp2.
    IF delete_list = `entryList`.
      DELETE t_cart WHERE productid = delete_pending.
    ELSE.
      DELETE t_saved WHERE productid = delete_pending.
    ENDIF.
    cart_refresh( ).
    client->message_toast_display( |Product "{ name }" removed from cart| ).

  ENDMETHOD.


  METHOD cart_edit_toggle.

    " Cart._toggleCfgModel: Delete mode for both lists and the page title
    " that says so
    DATA temp14 TYPE xsdboolean.
    DATA temp87 TYPE string.
    temp14 = boolc( in_delete = abap_false ).
    in_delete  = temp14.
    IF in_delete = abap_true.
      temp87 = `Edit Cart`.
    ELSE.
      temp87 = `Shopping Cart`.
    ENDIF.
    cart_title = temp87.

  ENDMETHOD.


  METHOD cart_show_product.

    " Cart._showProduct on a desktop: the product, with the cart still open
    " if it is
    DATA temp88 TYPE string.
    IF layout CP `Three*`.
      temp88 = `productCart`.
    ELSE.
      temp88 = `product`.
    ENDIF.
    product_route( productid = productid name = temp88 ).

  ENDMETHOD.


  METHOD cart_mirror.

    " the totalPrice formatter of the original, computed where the prices are
    DATA total TYPE ty_amount.

    FIELD-SYMBOLS <product> TYPE ty_s_product.

    DATA entry LIKE LINE OF t_cart.
        DATA temp89 TYPE ty_amount.
    DATA temp15 TYPE xsdboolean.
    DATA temp16 TYPE xsdboolean.
    LOOP AT t_cart INTO entry.
      " UNASSIGN first: inside a loop a field symbol stays assigned from the
      " previous round, so IS ASSIGNED alone would read the PREVIOUS row
      UNASSIGN <product>.
      READ TABLE t_all WITH KEY productid = entry-productid ASSIGNING <product>.
      IF <product> IS ASSIGNED.
        temp89 = <product>-price.
        total = total + temp89 * entry-quantity.
      ENDIF.
    ENDLOOP.

    cart_total = |Total: { price_text( |{ total }| ) } EUR|.

    " formatter.hasItems - for Edit either list, for Proceed the cart
    temp15 = boolc( t_cart IS NOT INITIAL OR t_saved IS NOT INITIAL ).
    cart_any    = temp15.
    temp16 = boolc( t_cart IS NOT INITIAL ).
    cart_filled = temp16.

    " entryList and saveForLaterList both sort by Name in the original, and the
    " checkout's two cart lists bind the same table
    SORT t_cart BY name AS TEXT.
    SORT t_saved BY name AS TEXT.

    " the mirror is what keeps the reading control quiet - it compares by
    " value and fires only on a difference
    CLEAR s_storage-value.
    s_storage-value-cart = t_cart.
    s_storage-value-saved = t_saved.

  ENDMETHOD.


  METHOD cart_refresh.
    DATA temp90 TYPE string_table.

    " the mirror plus the WRITE half: the same two tables into the browser's
    " local storage, under the key the original uses. Only a round-trip that
    " CHANGED the cart writes. Startup and the restore itself mirror without
    " writing (cart_mirror): the app knows nothing about the browser's cart
    " when model_init runs, and a write there put an empty cart over the
    " stored one before the reading control had reported it - which is
    " exactly the cart that went missing on every app restart
    cart_mirror( ).

    " STORE_DATA takes ONE argument and the frontend destructures it as
    " \{ TYPE, PREFIX, KEY, VALUE \}: an argument that parses as JSON is embedded
    " as real JSON, anything else stays a string. `${ _bind( s_storage ) }` -
    " what sample z2ui5_cl_smp_app_327 passes - is a BINDING, which only a
    " VIEW-WIRED action has UI5 resolve; from a handler the action is queued
    " and the argument arrives as the literal text `${/S_STORAGE}`. Until
    " abap2UI5 8574816 (2026-09-14, in the pin since #211) that text was
    " destructured as the payload, all four parts undefined, and an empty
    " VALUE is the frontend's signal to REMOVE the key - so this wrote nothing,
    " ever, and said nothing either. The frontend reads a string payload as a
    " MODEL PATH now and resolves it itself, so the binding form works from a
    " handler too; the payload stays composed here because a JSON argument is
    " the form that works on every pin this class has run on
    CLEAR temp90.
    INSERT storage_json( ) INTO TABLE temp90.
    client->follow_up_action( val   = client->cs_event-store_data
                              t_arg = temp90 ).

  ENDMETHOD.


  METHOD storage_json.

    " the STORE_DATA payload, as JSON: the same two tables the Storage control
    " holds in its bound `value`, so what is written is what the control reads
    " back and compares against, and it stays quiet on the next render
    result = |\{"TYPE":"{ s_storage-type }","PREFIX":"{ s_storage-prefix }",| &&
             |"KEY":"{ s_storage-key }","VALUE":\{| &&
             |"CART":{ entries_json( t_cart ) },"SAVED":{ entries_json( t_saved ) }\}\}|.

  ENDMETHOD.


  METHOD entries_json.

    " a JSON array of the fields the bound value carries back
    DATA rows TYPE string.
    DATA entry LIKE LINE OF entries.
    rows = ``.

    LOOP AT entries INTO entry.
      IF rows IS NOT INITIAL.
        rows = |{ rows },|.
      ENDIF.
      rows = |{ rows }\{"PRODUCTID":"{ json_escape( entry-productid ) }",| &&
             |"CATEGORY":"{ json_escape( entry-category ) }",| &&
             |"NAME":"{ json_escape( entry-name ) }",| &&
             |"PICTUREURL":"{ json_escape( entry-pictureurl ) }",| &&
             |"PRICE_TEXT":"{ json_escape( entry-price_text ) }",| &&
             |"CURRENCYCODE":"{ json_escape( entry-currencycode ) }",| &&
             |"QUANTITY":{ entry-quantity },| &&
             |"STATUS_TEXT":"{ json_escape( entry-status_text ) }",| &&
             |"STATUS_STATE":"{ json_escape( entry-status_state ) }"\}|.
    ENDLOOP.

    result = |[{ rows }]|.

  ENDMETHOD.


  METHOD json_escape.

    " the characters a JSON string cannot carry raw: the two delimiters and
    " the three line/tab controls a text field can hold (same shape as
    " samples-stack app 489). The backslash first, or it would escape the
    " escapes added after it
    result = replace( val = val    sub = `\`  with = `\\` occ = 0 ).
    result = replace( val = result sub = |\n| with = `\n`  occ = 0 ).
    result = replace( val = result sub = |\r| with = `\r`  occ = 0 ).
    result = replace( val = result sub = |\t| with = `\t`  occ = 0 ).
    result = replace( val = result sub = `"`  with = `\"`  occ = 0 ).

  ENDMETHOD.


  METHOD cart_restore.

    " NOTHING IS PARSED HERE. `value` is bound two-way
    " (client->_bind( s_storage-value ) on the Storage control), so the
    " value the control read out of the browser is written into the model by
    " UI5, travels back with THIS very event, and the framework has put it
    " into s_storage-value before on_event( ) runs - whole_value_apply in
    " z2ui5_cl_ui5_srv_model converts a whole object with
    " to_abap( iv_corresponding = abap_true ), which IS the
    " corresponding-only mapping an app would otherwise reach a JSON reader
    " for. The stored payload is nested (two arrays of rows), and nested is
    " exactly the case a hand-written `find` walk does not answer: binding
    " the value is the answer instead.
    DATA stored LIKE s_storage-value.
    FIELD-SYMBOLS <entry> LIKE LINE OF t_cart.
      DATA fresh TYPE /z2ui5/cl_smpc_demo_004=>ty_s_entry.
    stored = s_storage-value.
    t_cart  = stored-cart.
    t_saved = stored-saved.

    " the rows keep their product and quantity; what the lists show of a
    " product is taken from the catalogue again, which also fills the fields
    " a cart stored by an older version of this class does not carry
    LOOP AT t_cart ASSIGNING <entry>.
      fresh = entry_of( <entry>-productid ).
      IF fresh-productid IS NOT INITIAL.
        fresh-quantity = <entry>-quantity.
        <entry> = fresh.
      ENDIF.
    ENDLOOP.
    LOOP AT t_saved ASSIGNING <entry>.
      fresh = entry_of( <entry>-productid ).
      IF fresh-productid IS NOT INITIAL.
        fresh-quantity = <entry>-quantity.
        <entry> = fresh.
      ENDIF.
    ENDLOOP.

    " mirror, no write, when what was read IS what is stored - the mirror is
    " what stops the reading control from reporting it again on the next
    " render. A refreshed row is written back, so the key holds the same
    cart_mirror( ).
    IF s_storage-value <> stored.
      cart_refresh( ).
    ENDIF.

  ENDMETHOD.


  METHOD entry_of.

    FIELD-SYMBOLS <product> TYPE /z2ui5/cl_smpc_demo_004=>ty_s_product.
    READ TABLE t_all WITH KEY productid = productid ASSIGNING <product>.
    IF <product> IS NOT ASSIGNED.
      RETURN.
    ENDIF.

    CLEAR result.
    result-productid = <product>-productid.
    result-category = <product>-category.
    result-name = <product>-name.
    result-pictureurl = picture_url( <product>-pictureurl ).
    result-price_text = price_text( <product>-price ).
    result-currencycode = <product>-currencycode.
    result-status_text = status_text( <product>-status ).
    result-status_state = status_state( <product>-status ).

  ENDMETHOD.


  METHOD input_check.

    " what the original's binding type does to a field on `change`: its
    " message as the value state text, or no state at all. The component is
    " the event argument, so an unknown name changes nothing
    FIELD-SYMBOLS <state> TYPE string.
    FIELD-SYMBOLS <text>  TYPE string.
    DATA temp92 TYPE string.

    ASSIGN COMPONENT field OF STRUCTURE s_state TO <state>.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.
    ASSIGN COMPONENT field OF STRUCTURE s_state_text TO <text>.
    IF sy-subrc <> 0.
      RETURN.
    ENDIF.

    <text>  = input_error( field ).
    IF <text> IS INITIAL.
      temp92 = `None`.
    ELSE.
      temp92 = `Error`.
    ENDIF.
    <state> = temp92.
    messages_refresh( ).

  ENDMETHOD.


  METHOD input_error.

    " the constraints of the original's value bindings, one input each -
    " `type: 'StringType', constraints: { minLength, search }` and, for the
    " e-mail, its own EmailType. matches( ) anchors the whole value, which is
    " what the original's ^...$ do
    CASE field.
      WHEN `CC_NAME`.
        result = string_error( val = cc_name min = 3 regex = `[a-zA-Z]+ ?[a-zA-Z]+` ).
      WHEN `CC_NUMBER`.
        result = string_error( val = cc_number min = 16 regex = `[0-9-]+` ).
      WHEN `CC_CODE`.
        result = string_error( val = cc_code min = 3 regex = `[0-9]+` ).
      WHEN `CC_EXPIRE`.
        result = string_error( val = cc_expire min = 7 max = 7 ).
      WHEN `COD_FIRSTNAME`.
        result = string_error( val = cod_firstname min = 2 ).
      WHEN `COD_LASTNAME`.
        result = string_error( val = cod_lastname min = 2 ).
      WHEN `COD_PHONE`.
        result = string_error( val = cod_phone min = 0 regex = `[(0-9+]+[) ]?[0-9/ ]+` ).
      WHEN `COD_EMAIL`.
        " model/EmailType.js - the demo kit's own regex, and its own message
        IF string_error( val   = cod_email
                         min   = 0
                         regex = `[a-zA-Z0-9_]+[a-zA-Z0-9_+.-]*@[a-zA-Z0-9_]+([-.][a-zA-Z0-9_]+)*\.[a-zA-Z]{2,}` )
           IS NOT INITIAL.
          result = |"{ cod_email }" is not a valid email address|.
        ENDIF.
      WHEN `INV_ADDRESS`.
        result = string_error( val = inv_address min = 4 regex = `[a-zA-Z-]+\.? ?[0-9a-zA-Z ]*` ).
      WHEN `INV_CITY`.
        result = string_error( val = inv_city min = 3 regex = `[a-zA-Z ]+` ).
      WHEN `INV_ZIP`.
        result = string_error( val = inv_zip min = 3 regex = `[0-9]+` ).
      WHEN `INV_COUNTRY`.
        result = string_error( val = inv_country min = 2 regex = `[a-zA-Z]+` ).
      WHEN `DEL_ADDRESS`.
        result = string_error( val = del_address min = 4 regex = `[a-zA-Z-]+\.? ?[0-9a-zA-Z ]*` ).
      WHEN `DEL_CITY`.
        result = string_error( val = del_city min = 3 regex = `[a-zA-Z ]+` ).
      WHEN `DEL_ZIP`.
        result = string_error( val = del_zip min = 3 regex = `[0-9]+` ).
      WHEN `DEL_COUNTRY`.
        result = string_error( val = del_country min = 2 regex = `[a-zA-Z]+` ).
    ENDCASE.

  ENDMETHOD.


  METHOD string_error.

    " sap.ui.model.type.String.validateValue: every violated constraint adds
    " the message of the UI5 message bundle, and SimpleType.combineMessages
    " ends each with a period once there is more than one
    DATA messages TYPE string_table.
      DATA temp93 LIKE LINE OF messages.
      DATA temp94 LIKE LINE OF messages.
      FIELD-SYMBOLS <temp95> LIKE LINE OF messages.
      DATA temp96 LIKE sy-tabix.

    IF strlen( val ) < min.
      temp93 = |Enter a value with at least { min } characters|.
      INSERT temp93 INTO TABLE messages.
    ENDIF.
    IF max > 0 AND strlen( val ) > max.
      temp94 = |Enter a value with no more than { max } characters|.
      INSERT temp94 INTO TABLE messages.
    ENDIF.
    IF regex IS NOT INITIAL AND NOT matches( val = val regex = regex ) ##REGEX_POSIX.
      INSERT `Enter a valid value` INTO TABLE messages.
    ENDIF.

    IF lines( messages ) = 1.
      temp96 = sy-tabix.
      READ TABLE messages INDEX 1 ASSIGNING <temp95>.
      sy-tabix = temp96.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      result = <temp95>.
    ELSEIF lines( messages ) > 1.
      result = concat_lines_of( table = messages sep = `. ` ) && `.`.
    ENDIF.

  ENDMETHOD.


  METHOD step_valid.
    DATA field LIKE LINE OF fields.

    " _checkInputFields: a step passes when no input of it fails its type
    result = abap_true.
    LOOP AT fields INTO field.
      IF input_error( field ) IS NOT INITIAL.
        result = abap_false.
        RETURN.
      ENDIF.
    ENDLOOP.

  ENDMETHOD.


  METHOD steps_check.

    " _checkStep for all four steps at once: each flag is bound to its step's
    " `validated`, which is what shows or hides the step's Next button
    DATA temp97 TYPE string_table.
    DATA temp99 TYPE string_table.
    DATA temp101 TYPE string_table.
    DATA temp103 TYPE string_table.
    CLEAR temp97.
    INSERT `CC_NAME` INTO TABLE temp97.
    INSERT `CC_NUMBER` INTO TABLE temp97.
    INSERT `CC_CODE` INTO TABLE temp97.
    INSERT `CC_EXPIRE` INTO TABLE temp97.
    cc_valid  = step_valid( temp97 ).
    CLEAR temp99.
    INSERT `COD_FIRSTNAME` INTO TABLE temp99.
    INSERT `COD_LASTNAME` INTO TABLE temp99.
    INSERT `COD_PHONE` INTO TABLE temp99.
    INSERT `COD_EMAIL` INTO TABLE temp99.
    cod_valid = step_valid( temp99 ).
    CLEAR temp101.
    INSERT `INV_ADDRESS` INTO TABLE temp101.
    INSERT `INV_CITY` INTO TABLE temp101.
    INSERT `INV_ZIP` INTO TABLE temp101.
    INSERT `INV_COUNTRY` INTO TABLE temp101.
    inv_valid = step_valid( temp101 ).
    CLEAR temp103.
    INSERT `DEL_ADDRESS` INTO TABLE temp103.
    INSERT `DEL_CITY` INTO TABLE temp103.
    INSERT `DEL_ZIP` INTO TABLE temp103.
    INSERT `DEL_COUNTRY` INTO TABLE temp103.
    del_valid = step_valid( temp103 ).

  ENDMETHOD.


  METHOD picture_url.

    " the original's pictureUrl formatter: `sap.ui.require.toUrl( )` against
    " the resource root the app declares for `sap/ui/demo/mock`. Here that
    " root is the demo kit's deployed copy of the folder (see c_base), so the
    " prefix is what gets replaced - a path without it is left alone rather
    " than silently prefixed, because then it is not a mock path
    DATA len TYPE i.
    len = strlen( c_mock_prefix ).

    result = val.
    IF strlen( result ) > len AND result(len) = c_mock_prefix.
      result = |{ c_base }{ result+len }|.
    ENDIF.

  ENDMETHOD.


  METHOD price_text.

    " the price formatter of the original: two decimals, "." between the
    " thousands and "," before them - a NumberFormat in the browser there,
    " ABAP here, because a format is not a decision the frontend should make
    DATA temp105 TYPE ty_amount.
    DATA amount LIKE temp105.
    DATA raw TYPE string.
    DATA whole TYPE string.
    DATA fraction TYPE string.
    DATA grouped TYPE string.
      DATA cut TYPE i.
    temp105 = val.
    amount = temp105.
    raw = |{ amount DECIMALS = 2 NUMBER = RAW }|.

    SPLIT raw AT `.` INTO whole fraction.
    grouped = ``.
    WHILE strlen( whole ) > 3.
      cut = strlen( whole ) - 3.
      grouped = |.{ substring( val = whole off = cut len = 3 ) }{ grouped }|.
      whole   = substring( val = whole len = cut ).
    ENDWHILE.

    result = |{ whole }{ grouped },{ fraction }|.

  ENDMETHOD.


  METHOD messages_refresh.

    " the message model: one Error per input whose type failed, with the
    " label of its field as the additional text - what the original's
    " handleValidation puts there, and what the footer button counts
    FIELD-SYMBOLS <state> TYPE string.
    FIELD-SYMBOLS <text>  TYPE string.
    FIELD-SYMBOLS <label> TYPE string.

    DATA temp106 TYPE ty_s_checks.
    DATA labels LIKE temp106.
    DATA temp107 LIKE t_messages.
        DATA temp108 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_message.
    CLEAR temp106.
    temp106-cc_name = `Cardholder's Name`.
    temp106-cc_number = `Card Number`.
    temp106-cc_code = `Security Code`.
    temp106-cc_expire = `Expiration Date (MM/YYYY)`.
    temp106-cod_firstname = `First Name`.
    temp106-cod_lastname = `Last Name`.
    temp106-cod_phone = `Phone Number`.
    temp106-cod_email = `E-mail Address`.
    temp106-inv_address = `Address`.
    temp106-inv_city = `City`.
    temp106-inv_zip = `Zip Code`.
    temp106-inv_country = `Country`.
    temp106-del_address = `Address`.
    temp106-del_city = `City`.
    temp106-del_zip = `Zip Code`.
    temp106-del_country = `Country`.
    labels = temp106.

    CLEAR temp107.
    t_messages = temp107.
    DO.
      ASSIGN COMPONENT sy-index OF STRUCTURE s_state TO <state>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      ASSIGN COMPONENT sy-index OF STRUCTURE s_state_text TO <text>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      ASSIGN COMPONENT sy-index OF STRUCTURE labels TO <label>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      IF <state> = `Error`.
        CLEAR temp108.
        temp108-type = `Error`.
        temp108-message = <text>.
        temp108-additionaltext = <label>.
        INSERT temp108 INTO TABLE t_messages.
      ENDIF.
    ENDDO.
    msg_count = lines( t_messages ).

  ENDMETHOD.


  METHOD messages_clear.

    " Messaging.removeAllMessages( ): the messages go, and with them the
    " value states they put on the fields - a ValueState is an enum, so
    " `None`, never empty
    FIELD-SYMBOLS <state> TYPE string.
    DATA temp109 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_checks.

    DO.
      ASSIGN COMPONENT sy-index OF STRUCTURE s_state TO <state>.
      IF sy-subrc <> 0.
        EXIT.
      ENDIF.
      <state> = `None`.
    ENDDO.
    CLEAR temp109.
    s_state_text = temp109.
    messages_refresh( ).

  ENDMETHOD.


  METHOD pay_type_apply.

    " the payment type becomes the branch and the new history value
    " (_oHistory.prevPaymentSelect)
    pay_type_prev = pay_type.
    wizard_branch( ).

  ENDMETHOD.


  METHOD delivery_apply.

    " the checkbox becomes the branch and the new history value
    " (_oHistory.prevDiffDeliverySelect)
    del_prev = del_different.
    wizard_branch( ).

  ENDMETHOD.


  METHOD wizard_branch.

    " goToPaymentStep and invoiceAddressComplete: the step after the payment
    " step and after the invoice step. A branch is an association, set from
    " here and re-issued on every render (sample z2ui5_cl_smp_app_202) -
    " sent as soon as the choice is made, because WizardStep._complete fires
    " complete and moves on in the same tick
    DATA temp110 TYPE string_table.
    DATA temp7 TYPE string.
    DATA temp112 TYPE string_table.
    DATA temp8 TYPE string.
    CLEAR temp110.
    INSERT `paymentTypeStep` INTO TABLE temp110.
    INSERT `setNextStep` INTO TABLE temp110.
    CASE pay_type.
      WHEN `Bank Transfer`.
        temp7 = `bankAccountStep`.
      WHEN `Cash on Delivery`.
        temp7 = `cashOnDeliveryStep`.
      WHEN OTHERS.
        temp7 = `creditCardStep`.
    ENDCASE.
    INSERT temp7 INTO TABLE temp110.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp110 ).
    CLEAR temp112.
    INSERT `invoiceStep` INTO TABLE temp112.
    INSERT `setNextStep` INTO TABLE temp112.
    IF del_different = abap_true.
      temp8 = `deliveryAddressStep`.
    ELSE.
      temp8 = `deliveryTypeStep`.
    ENDIF.
    INSERT temp8 INTO TABLE temp112.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp112 ).

  ENDMETHOD.


  METHOD wizard_to_step.
    DATA temp114 TYPE string_table.

    " _navToWizardStep: back to the wizard page, then to the step
    nav_to( nav = `wizardNavContainer` page = `wizardContentPage` ).
    CLEAR temp114.
    INSERT `shoppingCartWizard` INTO TABLE temp114.
    INSERT `goToStep` INTO TABLE temp114.
    INSERT step INTO TABLE temp114.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp114 ).

  ENDMETHOD.


  METHOD wizard_reset.

    " _handleSubmitOrCancel's reset: all progress discarded, back on the
    " first step, and the checkout model on its defaults again
    DATA temp116 TYPE string_table.
    CLEAR temp116.
    INSERT `shoppingCartWizard` INTO TABLE temp116.
    INSERT `discardProgress` INTO TABLE temp116.
    INSERT `contentsStep` INTO TABLE temp116.
    client->follow_up_action( val   = client->cs_event-control_by_id
                              t_arg = temp116 ).
    wizard_to_step( `contentsStep` ).

    pay_type      = `Credit Card`.
    pay_type_prev = pay_type.
    del_type      = `Standard Delivery`.
    del_different = abap_false.
    del_prev      = abap_false.
    CLEAR: cod_firstname, cod_lastname, cod_phone, cod_email,
           inv_address, inv_city, inv_zip, inv_country, inv_note,
           del_address, del_city, del_zip, del_country, del_note,
           cc_name, cc_number, cc_code, cc_expire,
           payment_passed, invoice_passed.
    messages_clear( ).
    steps_check( ).
    wizard_branch( ).

  ENDMETHOD.


  METHOD row_of.
    DATA temp9 TYPE ty_amount.

    CLEAR result.
    result-productid = product-productid.
    result-category = product-category.
    result-name = product-name.
    result-suppliername = product-suppliername.
    temp9 = product-price.
    result-price = temp9.
    result-price_text = price_text( product-price ).
    result-currencycode = product-currencycode.
    result-pictureurl = picture_url( product-pictureurl ).
    result-status = product-status.
    result-status_text = status_text( product-status ).
    result-status_state = status_state( product-status ).

  ENDMETHOD.


  METHOD status_text.

    " formatter.statusText - the i18n texts statusA/O/D
    DATA temp118 TYPE string.
    CASE status.
      WHEN `A`.
        temp118 = `Available`.
      WHEN `O`.
        temp118 = `Out of Stock`.
      WHEN `D`.
        temp118 = `Discontinued`.
      WHEN OTHERS.
        temp118 = status.
    ENDCASE.
    result = temp118.

  ENDMETHOD.


  METHOD status_state.

    " formatter.statusState
    DATA temp119 TYPE string.
    CASE status.
      WHEN `A`.
        temp119 = `Success`.
      WHEN `O`.
        temp119 = `Warning`.
      WHEN `D`.
        temp119 = `Error`.
      WHEN OTHERS.
        temp119 = `None`.
    ENDCASE.
    result = temp119.

  ENDMETHOD.


  METHOD model_init.

    FIELD-SYMBOLS <featured_product> TYPE ty_s_product.

    " localService/mockdata/ProductCategories.json - the categoryList of the
    " original sorts by CategoryName, so the rows are seeded verbatim (see
    " data_fidelity) and sorted at the end of model_init
    DATA temp120 LIKE t_categories.
    DATA temp121 LIKE LINE OF temp120.
    DATA temp122 LIKE t_featured.
    DATA temp123 LIKE LINE OF temp122.
    DATA temp124 LIKE t_all.
    DATA temp125 LIKE LINE OF temp124.
    DATA temp126 LIKE t_all.
    DATA temp127 LIKE LINE OF temp126.
    DATA temp128 LIKE t_all.
    DATA temp129 LIKE LINE OF temp128.
    DATA temp130 TYPE ty_t_row.
    DATA promoted LIKE temp130.
    DATA featured LIKE LINE OF t_featured.
    DATA random TYPE REF TO cl_abap_random_int.
    DATA second TYPE i.
    DATA first LIKE second.
    DATA temp131 TYPE /z2ui5/cl_smpc_demo_004=>ty_t_row.
    FIELD-SYMBOLS <temp10> LIKE LINE OF promoted.
    DATA temp11 LIKE sy-tabix.
    FIELD-SYMBOLS <temp12> LIKE LINE OF promoted.
    DATA temp13 LIKE sy-tabix.
    DATA temp133 TYPE string.
    DATA product LIKE LINE OF t_all.
      DATA temp134 LIKE sy-subrc.
        DATA temp135 TYPE /z2ui5/cl_smpc_demo_004=>ty_s_supplier.
    CLEAR temp120.
    temp121-category = `AC`.
    temp121-categoryname = `Accessories`.
    temp121-numberofproducts = 34.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `DC`.
    temp121-categoryname = `Desktop Computers`.
    temp121-numberofproducts = 5.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `FS`.
    temp121-categoryname = `Flat Screens`.
    temp121-numberofproducts = 3.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `KB`.
    temp121-categoryname = `Keyboards`.
    temp121-numberofproducts = 4.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `LT`.
    temp121-categoryname = `Laptops`.
    temp121-numberofproducts = 11.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `PR`.
    temp121-categoryname = `Printers`.
    temp121-numberofproducts = 9.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `ST`.
    temp121-categoryname = `Smartphones and Tablets`.
    temp121-numberofproducts = 9.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `MI`.
    temp121-categoryname = `Mice`.
    temp121-numberofproducts = 7.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `CSA`.
    temp121-categoryname = `Computer System Accessories`.
    temp121-numberofproducts = 7.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `GC`.
    temp121-categoryname = `Graphics Card`.
    temp121-numberofproducts = 4.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `SC`.
    temp121-categoryname = `Scanners`.
    temp121-numberofproducts = 4.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `SP`.
    temp121-categoryname = `Speakers`.
    temp121-numberofproducts = 3.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `SW`.
    temp121-categoryname = `Software`.
    temp121-numberofproducts = 8.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `TC`.
    temp121-categoryname = `Telecommunication`.
    temp121-numberofproducts = 3.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `SV`.
    temp121-categoryname = `Servers`.
    temp121-numberofproducts = 3.
    INSERT temp121 INTO TABLE temp120.
    temp121-category = `FST`.
    temp121-categoryname = `Flat Screen TVs`.
    temp121-numberofproducts = 3.
    INSERT temp121 INTO TABLE temp120.
    t_categories = temp120.

    " localService/mockdata/FeaturedProducts.json - the three panels of the
    " welcome page
    CLEAR temp122.
    temp123-productid = `HT-6132`.
    temp123-type = `Promoted`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-1000`.
    temp123-type = `Promoted`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-1113`.
    temp123-type = `Promoted`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-6130`.
    temp123-type = `Promoted`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-1040`.
    temp123-type = `Promoted`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-9992`.
    temp123-type = `Viewed`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-6130`.
    temp123-type = `Viewed`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-6110`.
    temp123-type = `Viewed`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-9997`.
    temp123-type = `Viewed`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-8000`.
    temp123-type = `Favorite`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-6100`.
    temp123-type = `Favorite`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-6111`.
    temp123-type = `Favorite`.
    INSERT temp123 INTO TABLE temp122.
    temp123-productid = `HT-1041`.
    temp123-type = `Favorite`.
    INSERT temp123 INTO TABLE temp122.
    t_featured = temp122.

    " localService/mockdata/Products.json - the full 123-row mock, verbatim
    CLEAR temp124.
    temp125-productid = `HT-1000`.
    temp125-name = `Notebook Basic 15`.
    temp125-category = `LT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Notebook Basic 15 with 2,80 GHz quad core, 15" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1000.jpg`.
    temp125-price = `956`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `30`.
    temp125-dimensiondepth = `18`.
    temp125-dimensionheight = `3`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1001`.
    temp125-name = `Notebook Basic 17`.
    temp125-category = `LT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Notebook Basic 17 with 2,80 GHz quad core, 17" LCD, 4 GB DDR3 RAM, 500 GB Hard Disc, Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1001.jpg`.
    temp125-price = `1249`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.5`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `29`.
    temp125-dimensiondepth = `17`.
    temp125-dimensionheight = `3.1`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1002`.
    temp125-name = `Notebook Basic 18`.
    temp125-category = `LT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Notebook Basic 18 with 2,80 GHz quad core, 18" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1002.jpg`.
    temp125-price = `1570`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `28`.
    temp125-dimensiondepth = `19`.
    temp125-dimensionheight = `2.5`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1003`.
    temp125-name = `Notebook Basic 19`.
    temp125-category = `LT`.
    temp125-suppliername = `Smartcards`.
    temp125-shortdescription = `Notebook Basic 19 with 2,80 GHz quad core, 19" LCD, 8 GB DDR3 RAM, 1000 GB Hard Disc, Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1003.jpg`.
    temp125-price = `1650`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `32`.
    temp125-dimensiondepth = `21`.
    temp125-dimensionheight = `4`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1007`.
    temp125-name = `ITelO Vault`.
    temp125-category = `AC`.
    temp125-suppliername = `Technocom`.
    temp125-shortdescription = `Digital Organizer with State-of-the-Art Storage Encryption`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1007.jpg`.
    temp125-price = `299`.
    temp125-currencycode = `EUR`.
    temp125-status = `D`.
    temp125-weight = `0.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `32`.
    temp125-dimensiondepth = `22`.
    temp125-dimensionheight = `3`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1010`.
    temp125-name = `Notebook Professional 15`.
    temp125-category = `AC`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Notebook Professional 15 with 2,80 GHz quad core, 15" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1010.jpg`.
    temp125-price = `1999`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `33`.
    temp125-dimensiondepth = `20`.
    temp125-dimensionheight = `3`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1011`.
    temp125-name = `Notebook Professional 17`.
    temp125-category = `LT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Notebook Professional 17 with 2,80 GHz quad core, 17" Multitouch LCD, 8 GB DDR3 RAM, 500 GB SSD - DVD-Writer (DVD-R/+R/-RW/-RAM),Windows 8 Pro`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1011.jpg`.
    temp125-price = `2299`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `4.1`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `33`.
    temp125-dimensiondepth = `23`.
    temp125-dimensionheight = `2`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1020`.
    temp125-name = `ITelO Vault Net`.
    temp125-category = `AC`.
    temp125-suppliername = `Technocom`.
    temp125-shortdescription = `Digital Organizer with State-of-the-Art Encryption for Storage and Network Communications`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1020.jpg`.
    temp125-price = `459`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `0.16`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `10`.
    temp125-dimensiondepth = `1.8`.
    temp125-dimensionheight = `17`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1021`.
    temp125-name = `ITelO Vault SAT`.
    temp125-category = `AC`.
    temp125-suppliername = `Technocom`.
    temp125-shortdescription = `Digital Organizer with State-of-the-Art Encryption for Storage and Secure Stellite Link`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1021.jpg`.
    temp125-price = `149`.
    temp125-currencycode = `EUR`.
    temp125-status = `D`.
    temp125-weight = `0.18`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `11`.
    temp125-dimensiondepth = `1.7`.
    temp125-dimensionheight = `18`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1022`.
    temp125-name = `Comfort Easy`.
    temp125-category = `AC`.
    temp125-suppliername = `Technocom`.
    temp125-shortdescription = `32 GB Digital Assistant with high-resolution color screen`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1022.jpg`.
    temp125-price = `1679`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `84`.
    temp125-dimensiondepth = `1.5`.
    temp125-dimensionheight = `14`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1023`.
    temp125-name = `Comfort Senior`.
    temp125-category = `AC`.
    temp125-suppliername = `Technocom`.
    temp125-shortdescription = `64 GB Digital Assistant with high-resolution color screen and synthesized voice output`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1023.jpg`.
    temp125-price = `512`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.8`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `80`.
    temp125-dimensiondepth = `1.6`.
    temp125-dimensionheight = `13`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1030`.
    temp125-name = `Ergo Screen E-I`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1030.jpg`.
    temp125-price = `230`.
    temp125-currencycode = `EUR`.
    temp125-status = `D`.
    temp125-weight = `21`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `37`.
    temp125-dimensiondepth = `12`.
    temp125-dimensionheight = `36`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1031`.
    temp125-name = `Ergo Screen E-II`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 1920 x 1200 @ 85Hz, Dot Pitch: 0.26mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1031.jpg`.
    temp125-price = `285`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `21`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `40.8`.
    temp125-dimensiondepth = `19`.
    temp125-dimensionheight = `43`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1032`.
    temp125-name = `Ergo Screen E-III`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 2560 x 1440 @ 85Hz, Dot Pitch: 0.25mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1032.jpg`.
    temp125-price = `345`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `21`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `40.8`.
    temp125-dimensiondepth = `19`.
    temp125-dimensionheight = `43`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1035`.
    temp125-name = `Flat Basic`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 1600 x 1200 @ 85Hz, Dot Pitch: 0.24mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1035.jpg`.
    temp125-price = `399`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `14`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `39`.
    temp125-dimensiondepth = `20`.
    temp125-dimensionheight = `41`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1036`.
    temp125-name = `Flat Future`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.26mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1036.jpg`.
    temp125-price = `430`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `15`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `45`.
    temp125-dimensiondepth = `26`.
    temp125-dimensionheight = `46`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1037`.
    temp125-name = `Flat XL`.
    temp125-category = `FT`.
    temp125-suppliername = `Very Best Screens`.
    temp125-shortdescription = `Optimum Hi-Resolution max. 2016 x 1512 @ 85Hz, Dot Pitch: 0.24mm`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1037.jpg`.
    temp125-price = `1230`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `17`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `54.5`.
    temp125-dimensiondepth = `22.1`.
    temp125-dimensionheight = `39.1`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1040`.
    temp125-name = `Laser Professional Eco`.
    temp125-category = `PR`.
    temp125-suppliername = `Alpha Printers`.
    temp125-shortdescription = `Print 2400 dpi image quality color documents at speeds of up to 32 ppm (color) or 36 ppm (monochrome), letter/A4. Powerful 500 MHz processor, 512MB of memory`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1040.jpg`.
    temp125-price = `830`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `32`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `51`.
    temp125-dimensiondepth = `46`.
    temp125-dimensionheight = `30`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1041`.
    temp125-name = `Laser Basic`.
    temp125-category = `PR`.
    temp125-suppliername = `Alpha Printers`.
    temp125-shortdescription = `Up to 22 ppm color or 24 ppm monochrome A4/letter, powerful 500 MHz processor and 128MB of memory`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1041.jpg`.
    temp125-price = `490`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `23`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `48`.
    temp125-dimensiondepth = `42`.
    temp125-dimensionheight = `26`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1042`.
    temp125-name = `Laser Allround`.
    temp125-category = `PR`.
    temp125-suppliername = `Alpha Printers`.
    temp125-shortdescription = `Print up to 25 ppm letter and 24 ppm A4 color or monochrome, with a first-page-out-time of less than 13 seconds for monochrome and less than 15 seconds for color`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1042.jpg`.
    temp125-price = `349`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `17`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `53`.
    temp125-dimensiondepth = `50`.
    temp125-dimensionheight = `65`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1050`.
    temp125-name = `Ultra Jet Super Color`.
    temp125-category = `PR`.
    temp125-suppliername = `Alpha Printers`.
    temp125-shortdescription = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB, Ethernet`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1050.jpg`.
    temp125-price = `139`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `41`.
    temp125-dimensiondepth = `41`.
    temp125-dimensionheight = `28`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1051`.
    temp125-name = `Ultra Jet Mobile`.
    temp125-category = `PR`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `1000 dpi x 1000 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB - excellent dimensions for the small office`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1051.jpg`.
    temp125-price = `99`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `1.9`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `46`.
    temp125-dimensiondepth = `32`.
    temp125-dimensionheight = `25`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1052`.
    temp125-name = `Ultra Jet Super Highspeed`.
    temp125-category = `PR`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `4800 dpi x 1200 dpi - up to 35 ppm (mono) / up to 34 ppm (color) - capacity: 250 sheets - Hi-Speed USB2.0, Ethernet`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1052.jpg`.
    temp125-price = `170`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `18`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `41`.
    temp125-dimensiondepth = `41`.
    temp125-dimensionheight = `28`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1055`.
    temp125-name = `Multi Print`.
    temp125-category = `PR`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `1000 dpi x 1000 dpi - up to 16 ppm (mono) / up to 15 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 1200dpi x 2400dpi)`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1055.jpg`.
    temp125-price = `99`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `6.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `55`.
    temp125-dimensiondepth = `45`.
    temp125-dimensionheight = `29`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1056`.
    temp125-name = `Multi Color`.
    temp125-category = `PR`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `1200 dpi x 1200 dpi - up to 25 ppm (mono) / up to 24 ppm (color)- capacity 80 sheets - scanner (216 x 297 mm, 2400dpi x 4800dpi, high resolution)`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1056.jpg`.
    temp125-price = `119`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `4.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `51`.
    temp125-dimensiondepth = `41.3`.
    temp125-dimensionheight = `22`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1060`.
    temp125-name = `Cordless Mouse`.
    temp125-category = `MI`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Cordless Optical USB MI, Laptop, Color: Black, Plug&Play`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1060.jpg`.
    temp125-price = `9`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `0.09`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `6`.
    temp125-dimensiondepth = `14.5`.
    temp125-dimensionheight = `3.5`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1061`.
    temp125-name = `Speed Mouse`.
    temp125-category = `MI`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Optical USB, PS/2 Mouse, Color: Blue, 3-button-functionality (incl. Scroll wheel)`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1061.jpg`.
    temp125-price = `7`.
    temp125-currencycode = `EUR`.
    temp125-status = `D`.
    temp125-weight = `0.09`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `7`.
    temp125-dimensiondepth = `15`.
    temp125-dimensionheight = `3.1`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1062`.
    temp125-name = `Track Mouse`.
    temp125-category = `MI`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Optical USB Mouse, Color: Red, 5-button-functionality(incl. Scroll wheel), Plug&Play`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1062.jpg`.
    temp125-price = `11`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `0.03`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `3`.
    temp125-dimensiondepth = `7`.
    temp125-dimensionheight = `4`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1063`.
    temp125-name = `Ergonomic Keyboard`.
    temp125-category = `KB`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Ergonomic USB Keyboard for Desktop, Plug&Play`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1063.jpg`.
    temp125-price = `14`.
    temp125-currencycode = `EUR`.
    temp125-status = `D`.
    temp125-weight = `2.1`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `50`.
    temp125-dimensiondepth = `21`.
    temp125-dimensionheight = `3.5`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1064`.
    temp125-name = `Internet Keyboard`.
    temp125-category = `KB`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Corded Keyboard with special keys for Internet Usability, USB`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1064.jpg`.
    temp125-price = `16`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `1.8`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `52`.
    temp125-dimensiondepth = `25`.
    temp125-dimensionheight = `3`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1065`.
    temp125-name = `Media Keyboard`.
    temp125-category = `KB`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Corded Ergonomic Keyboard with special keys for Media Usability, USB`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1065.jpg`.
    temp125-price = `26`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `2.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `51.4`.
    temp125-dimensiondepth = `23`.
    temp125-dimensionheight = `4`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1066`.
    temp125-name = `Mousepad`.
    temp125-category = `MI`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Nice mouse pad with ITelO Logo`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1066.jpg`.
    temp125-price = `6.99`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `80`.
    temp125-weightunit = `G`.
    temp125-dimensionwidth = `15`.
    temp125-dimensiondepth = `6`.
    temp125-dimensionheight = `0.2`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1067`.
    temp125-name = `Ergo Mousepad`.
    temp125-category = `MI`.
    temp125-suppliername = `Oxynum`.
    temp125-shortdescription = `Ergonomic mouse pad with ITelO Logo`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1067.jpg`.
    temp125-price = `8.99`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `80`.
    temp125-weightunit = `G`.
    temp125-dimensionwidth = `15`.
    temp125-dimensiondepth = `6`.
    temp125-dimensionheight = `0.2`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1068`.
    temp125-name = `Designer Mousepad`.
    temp125-category = `MI`.
    temp125-suppliername = `Fasttech`.
    temp125-shortdescription = `ITelO Mousepad Special Edition`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1068.jpg`.
    temp125-price = `12.99`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `90`.
    temp125-weightunit = `G`.
    temp125-dimensionwidth = `24`.
    temp125-dimensiondepth = `24`.
    temp125-dimensionheight = `0.6`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1069`.
    temp125-name = `Universal card reader`.
    temp125-category = `CSA`.
    temp125-suppliername = `Fasttech`.
    temp125-shortdescription = `Universal card reader`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1069.jpg`.
    temp125-price = `14`.
    temp125-currencycode = `EUR`.
    temp125-status = `O`.
    temp125-weight = `45`.
    temp125-weightunit = `G`.
    temp125-dimensionwidth = `6`.
    temp125-dimensiondepth = `6`.
    temp125-dimensionheight = `3`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1070`.
    temp125-name = `Proctra X`.
    temp125-category = `GC`.
    temp125-suppliername = `Ultrasonic United`.
    temp125-shortdescription = `Proctra X: PCI-E GDDR5 3072MB`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1070.jpg`.
    temp125-price = `70.9`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.255`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `22`.
    temp125-dimensiondepth = `35`.
    temp125-dimensionheight = `17`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1071`.
    temp125-name = `Gladiator MX`.
    temp125-category = `GC`.
    temp125-suppliername = `Ultrasonic United`.
    temp125-shortdescription = `Gladiator XLN: PCI-E GDDR5 3072MB DVI Out, TV Out low-noise`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1071.jpg`.
    temp125-price = `81.7`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `22`.
    temp125-dimensiondepth = `35`.
    temp125-dimensionheight = `17`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1072`.
    temp125-name = `Hurricane GX`.
    temp125-category = `GC`.
    temp125-suppliername = `Ultrasonic United`.
    temp125-shortdescription = `Hurricane GX: PCI-E 691 GFLOPS game-optimized`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1072.jpg`.
    temp125-price = `101.2`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.4`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `22`.
    temp125-dimensiondepth = `35`.
    temp125-dimensionheight = `17`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1073`.
    temp125-name = `Hurricane GX/LN`.
    temp125-category = `GC`.
    temp125-suppliername = `Smartcards`.
    temp125-shortdescription = `Hurricane GX/LN: PCI-E 691 GFLOPS game-optimized, low-noise.`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1073.jpg`.
    temp125-price = `139.99`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `0.4`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `22`.
    temp125-dimensiondepth = `35`.
    temp125-dimensionheight = `17`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1080`.
    temp125-name = `Photo Scan`.
    temp125-category = `SC`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - Hi-Speed USB - Bluetooth`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1080.jpg`.
    temp125-price = `129`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `2.3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `34`.
    temp125-dimensiondepth = `48`.
    temp125-dimensionheight = `5`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1081`.
    temp125-name = `Power Scan`.
    temp125-category = `SC`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `Flatbed scanner - 9.600 × 9.600 dpi - 216 x 297 mm - SCSI for backward compatibility`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1081.jpg`.
    temp125-price = `89`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `2.4`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `31`.
    temp125-dimensiondepth = `43`.
    temp125-dimensionheight = `7`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1082`.
    temp125-name = `Jet Scan Professional`.
    temp125-category = `SC`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `Flatbed scanner - Letter - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1082.jpg`.
    temp125-price = `169`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `3.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `33`.
    temp125-dimensiondepth = `41`.
    temp125-dimensionheight = `12`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1083`.
    temp125-name = `Jet Scan Professional`.
    temp125-category = `SC`.
    temp125-suppliername = `Printer for All`.
    temp125-shortdescription = `Flatbed scanner - A4 - 2400 dpi x 2400 dpi - 216 x 297 mm - add-on module`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1083.jpg`.
    temp125-price = `189`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `3.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `35`.
    temp125-dimensiondepth = `40`.
    temp125-dimensionheight = `10`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1085`.
    temp125-name = `Copymaster`.
    temp125-category = `PR`.
    temp125-suppliername = `Alpha Printers`.
    temp125-shortdescription = `Copymaster`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1085.jpg`.
    temp125-price = `1499`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `23.2`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `45`.
    temp125-dimensiondepth = `42`.
    temp125-dimensionheight = `22`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1090`.
    temp125-name = `Surround Sound`.
    temp125-category = `SP`.
    temp125-suppliername = `Speaker Experts`.
    temp125-shortdescription = `PC multimedia speakers - 5 Watt (Total)`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1090.jpg`.
    temp125-price = `39`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `3`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `12`.
    temp125-dimensiondepth = `10`.
    temp125-dimensionheight = `16`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1091`.
    temp125-name = `Blaster Extreme`.
    temp125-category = `SP`.
    temp125-suppliername = `Speaker Experts`.
    temp125-shortdescription = `PC multimedia speakers - 10 Watt (Total) - 2-way`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1091.jpg`.
    temp125-price = `26`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `1.4`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `13`.
    temp125-dimensiondepth = `11`.
    temp125-dimensionheight = `17.5`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    temp125-productid = `HT-1092`.
    temp125-name = `Sound Booster`.
    temp125-category = `SP`.
    temp125-suppliername = `Speaker Experts`.
    temp125-shortdescription = `PC multimedia speakers - optimized for Blutooth/A2DP`.
    temp125-pictureurl = `sap/ui/demo/mock/images/HT-1092.jpg`.
    temp125-price = `45`.
    temp125-currencycode = `EUR`.
    temp125-status = `A`.
    temp125-weight = `2.1`.
    temp125-weightunit = `KG`.
    temp125-dimensionwidth = `12.4`.
    temp125-dimensiondepth = `10.4`.
    temp125-dimensionheight = `18.1`.
    temp125-dimensionunit = `cm`.
    INSERT temp125 INTO TABLE temp124.
    t_all = temp124.
    CLEAR temp126.
    temp126 = t_all.
    temp127-productid = `HT-1100`.
    temp127-name = `Smart Office`.
    temp127-category = `SW`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Complete package, 1 User, Office Applications (word processing, spreadsheet, presentations)`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1100.jpg`.
    temp127-price = `89.9`.
    temp127-currencycode = `EUR`.
    temp127-status = `D`.
    temp127-weight = `1.2`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `15`.
    temp127-dimensiondepth = `6.5`.
    temp127-dimensionheight = `2.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1101`.
    temp127-name = `Smart Design`.
    temp127-category = `SW`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Complete package, 1 User, Image editing, processing`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1101.jpg`.
    temp127-price = `79.9`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `0.8`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `14`.
    temp127-dimensiondepth = `6.7`.
    temp127-dimensionheight = `24`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1102`.
    temp127-name = `Smart Network`.
    temp127-category = `SW`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Complete package, 1 User, Network Software Utilities, Useful Applications and Documentation`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1102.jpg`.
    temp127-price = `69`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.8`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `16`.
    temp127-dimensiondepth = `6`.
    temp127-dimensionheight = `27`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1103`.
    temp127-name = `Smart Multimedia`.
    temp127-category = `SW`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Complete package, 1 User, different Multimedia applications, playing music, watching DVDs, only with this Smart package`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1103.jpg`.
    temp127-price = `77`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.8`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `11`.
    temp127-dimensiondepth = `3.4`.
    temp127-dimensionheight = `22`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1104`.
    temp127-name = `Smart Games`.
    temp127-category = `SW`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Complete package, 1 User, various games for amusement, logic, action, jump&run`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1104.jpg`.
    temp127-price = `55`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `1.1`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `10`.
    temp127-dimensiondepth = `3`.
    temp127-dimensionheight = `30`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1105`.
    temp127-name = `Smart Internet Antivirus`.
    temp127-category = `SW`.
    temp127-suppliername = `Brainsoft`.
    temp127-shortdescription = `Complete package, 1 User, highly recommended for internet users as anti-virus protection`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1105.jpg`.
    temp127-price = `29`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.7`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `16`.
    temp127-dimensiondepth = `4`.
    temp127-dimensionheight = `21`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1106`.
    temp127-name = `Smart Firewall`.
    temp127-category = `SW`.
    temp127-suppliername = `Brainsoft`.
    temp127-shortdescription = `Complete package, 1 User, recommended for internet users, protect your PC against cyber-crime`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1106.jpg`.
    temp127-price = `34`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.9`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `17.9`.
    temp127-dimensiondepth = `4.2`.
    temp127-dimensionheight = `23.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1107`.
    temp127-name = `Smart Money`.
    temp127-category = `SW`.
    temp127-suppliername = `Brainsoft`.
    temp127-shortdescription = `Complete package, 1 User, bring your money in your mind, see what you have and what you want`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1107.jpg`.
    temp127-price = `29.9`.
    temp127-currencycode = `EUR`.
    temp127-status = `D`.
    temp127-weight = `0.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `12`.
    temp127-dimensiondepth = `1.5`.
    temp127-dimensionheight = `19`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1110`.
    temp127-name = `PC Lock`.
    temp127-category = `CSA`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Robust 3m anti-burglary protection for your laptop computer`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1110.jpg`.
    temp127-price = `8.9`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.03`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `20`.
    temp127-dimensiondepth = `8`.
    temp127-dimensionheight = `4.3`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1111`.
    temp127-name = `Notebook Lock`.
    temp127-category = `CSA`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Robust 1m anti-burglary protection for your desktop computer`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1111.jpg`.
    temp127-price = `6.9`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.02`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `31`.
    temp127-dimensiondepth = `9`.
    temp127-dimensionheight = `7`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1112`.
    temp127-name = `Web cam reality`.
    temp127-category = `CSA`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Color webcam, color, High-Speed USB`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1112.jpg`.
    temp127-price = `39`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.075`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `9`.
    temp127-dimensiondepth = `8.2`.
    temp127-dimensionheight = `1.3`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1113`.
    temp127-name = `Screen clean`.
    temp127-category = `CSA`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `10 separately packed screen wipes`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1113.jpg`.
    temp127-price = `2.3`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.05`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `2`.
    temp127-dimensiondepth = `2`.
    temp127-dimensionheight = `0.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1114`.
    temp127-name = `Fabric bag professional`.
    temp127-category = `CSA`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Notebook bag, plenty of room for stationery and writing materials`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1114.jpg`.
    temp127-price = `31`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `1.8`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `42`.
    temp127-dimensiondepth = `32`.
    temp127-dimensionheight = `7`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1115`.
    temp127-name = `Wireless DSL Router`.
    temp127-category = `TC`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Wireless DSL Router (available in blue, black and silver)`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1115.jpg`.
    temp127-price = `49`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `0.45`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `19.3`.
    temp127-dimensiondepth = `18`.
    temp127-dimensionheight = `5`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1116`.
    temp127-name = `Wireless DSL Router / Repeater`.
    temp127-category = `TC`.
    temp127-suppliername = `Red Point Stores`.
    temp127-shortdescription = `Wireless DSL Router / Repeater (available in blue, black and silver)`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1116.jpg`.
    temp127-price = `59`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.45`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `19.3`.
    temp127-dimensiondepth = `18`.
    temp127-dimensionheight = `5`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1117`.
    temp127-name = `Wireless DSL Router / Repeater and Print Server`.
    temp127-category = `TC`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Wireless DSL Router / Repeater and Print Server (available in blue, black and silver)`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1117.jpg`.
    temp127-price = `69`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `0.45`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `19.3`.
    temp127-dimensiondepth = `18`.
    temp127-dimensionheight = `5`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1118`.
    temp127-name = `USB Stick`.
    temp127-category = `CSA`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `USB 2.0 High-Speed 64 GB`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1118.jpg`.
    temp127-price = `35`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.015`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `1.5`.
    temp127-dimensiondepth = `8.7`.
    temp127-dimensionheight = `1.2`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1120`.
    temp127-name = `Cordless Bluetooth Keyboard, english international`.
    temp127-category = `KB`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Cordless Bluetooth Keyboard with English keys`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1120.jpg`.
    temp127-price = `29`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `1`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `51.4`.
    temp127-dimensiondepth = `23`.
    temp127-dimensionheight = `4`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1137`.
    temp127-name = `Flat XXL`.
    temp127-category = `FS`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Optimum Hi-Resolution max. 2048 × 1536 @ 85Hz, Dot Pitch: 0.24mm`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1137.jpg`.
    temp127-price = `1430`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `18`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `54`.
    temp127-dimensiondepth = `22`.
    temp127-dimensionheight = `38`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1138`.
    temp127-name = `Pocket Mouse`.
    temp127-category = `MI`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Portable pocket Mouse with retracting cord`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1138.jpg`.
    temp127-price = `23`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.02`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `0.3`.
    temp127-dimensiondepth = `0.5`.
    temp127-dimensionheight = `1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1210`.
    temp127-name = `PC Power Station`.
    temp127-category = `DC`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `PC Power Station with 3,4 Ghz quad-core, 32 GB DDR3 SDRAM, feels like a PC, Windows 8 Pro`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1210.jpg`.
    temp127-price = `2399`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `2.3`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `28`.
    temp127-dimensiondepth = `31`.
    temp127-dimensionheight = `43`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1500`.
    temp127-name = `Server Basic`.
    temp127-category = `SV`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Dual socket, quad-core processing server with 1333 MHz Front Side Bus with 10Gb connectivity`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1500.jpg`.
    temp127-price = `5000`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `18`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `34`.
    temp127-dimensiondepth = `35`.
    temp127-dimensionheight = `23`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1501`.
    temp127-name = `Server Professional`.
    temp127-category = `SV`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 10Gb connectivity`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1501.jpg`.
    temp127-price = `15000`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `25`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `29`.
    temp127-dimensiondepth = `30`.
    temp127-dimensionheight = `27`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1502`.
    temp127-name = `Server Power Pro`.
    temp127-category = `SV`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `Dual socket, quad-core processing server with 1644 MHz Front Side Bus with 100Gb connectivity`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1502.jpg`.
    temp127-price = `25000`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `35`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `22`.
    temp127-dimensiondepth = `27.3`.
    temp127-dimensionheight = `37`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6130`.
    temp127-name = `Flat Watch HD32`.
    temp127-category = `FST`.
    temp127-suppliername = `Very Best Screens`.
    temp127-shortdescription = `32-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6130.jpg`.
    temp127-price = `1459`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `2.6`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `78`.
    temp127-dimensiondepth = `22.1`.
    temp127-dimensionheight = `55`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6131`.
    temp127-name = `Flat Watch HD37`.
    temp127-category = `FST`.
    temp127-suppliername = `Very Best Screens`.
    temp127-shortdescription = `37-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6131.jpg`.
    temp127-price = `1199`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `2.2`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `99.1`.
    temp127-dimensiondepth = `26`.
    temp127-dimensionheight = `61`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6132`.
    temp127-name = `Flat Watch HD41`.
    temp127-category = `FST`.
    temp127-suppliername = `Very Best Screens`.
    temp127-shortdescription = `41-inch, 1366x768 Pixel, 16:9, HDTV ready`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6132.jpg`.
    temp127-price = `899`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `1.8`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `128`.
    temp127-dimensiondepth = `23`.
    temp127-dimensionheight = `79.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-7030`.
    temp127-name = `Platinberry`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `Our new multifunctional Handheld with phone function in platinum`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-7030.jpg`.
    temp127-price = `549`.
    temp127-currencycode = `EUR`.
    temp127-status = `D`.
    temp127-weight = `0.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `8.1`.
    temp127-dimensiondepth = `13`.
    temp127-dimensionheight = `12.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-7020`.
    temp127-name = `Goldberry`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `Our new multifunctional Handheld with phone function in gold`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-7020.jpg`.
    temp127-price = `549`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `8.1`.
    temp127-dimensiondepth = `13`.
    temp127-dimensionheight = `12.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-7010`.
    temp127-name = `Silverberry`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `Our new multifunctional Handheld with phone function in silver`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-7010.jpg`.
    temp127-price = `549`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `8.1`.
    temp127-dimensiondepth = `13`.
    temp127-dimensionheight = `12.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-7000`.
    temp127-name = `Copperberry`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `Our new multifunctional Handheld with phone function in copper`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-7000.jpg`.
    temp127-price = `549`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `8.1`.
    temp127-dimensiondepth = `13`.
    temp127-dimensionheight = `12.1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1095`.
    temp127-name = `Lovely Sound 5.1 Wireless`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `5.1 Headset, 40 Hz-20 kHz, Wireless`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1095.jpg`.
    temp127-price = `49`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `80`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `24`.
    temp127-dimensiondepth = `19`.
    temp127-dimensionheight = `23`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1096`.
    temp127-name = `Lovely Sound 5.1`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `5.1 Headset, 40 Hz-20 kHz, 3m cable`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1096.jpg`.
    temp127-price = `39`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `130`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `25`.
    temp127-dimensiondepth = `17`.
    temp127-dimensionheight = `19`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-1097`.
    temp127-name = `Lovely Sound Stereo`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `5.1 Headset, 40 Hz-20 kHz, 1m cable`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-1097.jpg`.
    temp127-price = `29`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `60`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `21.3`.
    temp127-dimensiondepth = `2.4`.
    temp127-dimensionheight = `19.7`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6123`.
    temp127-name = `Power Pro Player 80`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `MP3-Player with 80 GB SSD and Color Display, can play movies`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6123.jpg`.
    temp127-price = `299`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `267`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `4`.
    temp127-dimensiondepth = `6`.
    temp127-dimensionheight = `0.8`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6122`.
    temp127-name = `Power Pro Player 40`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `MP3-Player with 40 GB HDD and Color Display, can play movies`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6122.jpg`.
    temp127-price = `167`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `266`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `5.1`.
    temp127-dimensiondepth = `8`.
    temp127-dimensionheight = `9.2`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6121`.
    temp127-name = `ITelo Jog-Mate`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `ITelo Jog-Mate 64 GB HDD and Color Display, can play movies`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6121.jpg`.
    temp127-price = `63`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `134`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `5.1`.
    temp127-dimensiondepth = `8`.
    temp127-dimensionheight = `9.2`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6120`.
    temp127-name = `ITelo MusicStick`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `64 GB USB Music-on-a-Stick`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6120.jpg`.
    temp127-price = `45`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `134`.
    temp127-weightunit = `G`.
    temp127-dimensionwidth = `1.5`.
    temp127-dimensiondepth = `6`.
    temp127-dimensionheight = `1`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6111`.
    temp127-name = `Record Movie`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `160 GB HDD, CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6111.jpg`.
    temp127-price = `288`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `3.1`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `38`.
    temp127-dimensiondepth = `26`.
    temp127-dimensionheight = `6.2`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6110`.
    temp127-name = `Play Movie`.
    temp127-category = `AC`.
    temp127-suppliername = `Fasttech`.
    temp127-shortdescription = `CD-RW, DVD+R/RW, DVD-R/RW, MPEG 2 (Video-DVD), MPEG 4, VCD, SVCD, DivX, Xvid`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6110.jpg`.
    temp127-price = `130`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `2.4`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `37`.
    temp127-dimensiondepth = `24`.
    temp127-dimensionheight = `6`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6102`.
    temp127-name = `Beam Breaker B-3`.
    temp127-category = `AC`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `1080p, DLP max. 12,3 Meter, 3D-ready`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6102.jpg`.
    temp127-price = `889`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `2.5`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `30.4`.
    temp127-dimensiondepth = `23.1`.
    temp127-dimensionheight = `23`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6101`.
    temp127-name = `Beam Breaker B-2`.
    temp127-category = `AC`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `1080p, DLP max.9,34 Meter, 2D-ready`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6101.jpg`.
    temp127-price = `679`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `2`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `30.4`.
    temp127-dimensiondepth = `23.1`.
    temp127-dimensionheight = `23`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2002`.
    temp127-name = `Portable DVD Player with 9" LCD Monitor`.
    temp127-category = `AC`.
    temp127-suppliername = `Technocom`.
    temp127-shortdescription = `9" LCD Screen, storage holds up to 8 hours, 2 speakers included`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2002.jpg`.
    temp127-price = `853.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `D`.
    temp127-weight = `0.72`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `21`.
    temp127-dimensiondepth = `16.5`.
    temp127-dimensionheight = `14`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-6100`.
    temp127-name = `Beam Breaker B-1`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `720p, DLP Projector max. 8,45 Meter, 2D`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-6100.jpg`.
    temp127-price = `469`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `1.7`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `30.4`.
    temp127-dimensiondepth = `23.1`.
    temp127-dimensionheight = `23`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2027`.
    temp127-name = `Removable CD/DVD Laser Labels`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `Removable jewel case labels, zero residues (100)`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2027.jpg`.
    temp127-price = `8.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.15`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `5.5`.
    temp127-dimensiondepth = `2`.
    temp127-dimensionheight = `2`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2026`.
    temp127-name = `Audio/Video Cable Kit - 4m`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `Quality cables for notebooks and projectors`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2026.jpg`.
    temp127-price = `29.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `D`.
    temp127-weight = `0.2`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `21`.
    temp127-dimensiondepth = `10.2`.
    temp127-dimensionheight = `13`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2025`.
    temp127-name = `CD/DVD case: 264 sleeves`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `Organizer and protective case for 264 CDs and DVDs`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2025.jpg`.
    temp127-price = `44.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.65`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `13`.
    temp127-dimensiondepth = `13`.
    temp127-dimensionheight = `20`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2001`.
    temp127-name = `10" Portable DVD player`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `10" LCD Screen, storage battery holds up to 8 hours`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2001.jpg`.
    temp127-price = `449.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `A`.
    temp127-weight = `0.84`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `24`.
    temp127-dimensiondepth = `19.5`.
    temp127-dimensionheight = `29`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    temp127-productid = `HT-2000`.
    temp127-name = `7" Widescreen Portable DVD Player w MP3`.
    temp127-category = `AC`.
    temp127-suppliername = `Titanium`.
    temp127-shortdescription = `7" LCD Screen, storage battery holds up to 6 hours!`.
    temp127-pictureurl = `sap/ui/demo/mock/images/HT-2000.jpg`.
    temp127-price = `249.99`.
    temp127-currencycode = `EUR`.
    temp127-status = `O`.
    temp127-weight = `0.79`.
    temp127-weightunit = `KG`.
    temp127-dimensionwidth = `21.4`.
    temp127-dimensiondepth = `19`.
    temp127-dimensionheight = `27.6`.
    temp127-dimensionunit = `cm`.
    INSERT temp127 INTO TABLE temp126.
    t_all = temp126.
    CLEAR temp128.
    temp128 = t_all.
    temp129-productid = `HT-1603`.
    temp129-name = `Gaming Monster Pro`.
    temp129-category = `DC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `3,4 Ghz quad core, 16 GB DDR3 SDRAM, 4000 GB Hard Disc, Graphic Card: Hurricane GX, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1603.jpg`.
    temp129-price = `1700`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `6.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `27`.
    temp129-dimensiondepth = `28`.
    temp129-dimensionheight = `42`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1602`.
    temp129-name = `Gaming Monster`.
    temp129-category = `DC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `3,4 Ghz quad core, 8 GB DDR3 SDRAM, 2000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1602.jpg`.
    temp129-price = `1200`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `5.9`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `26.5`.
    temp129-dimensiondepth = `34`.
    temp129-dimensionheight = `47`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1601`.
    temp129-name = `Family PC Pro`.
    temp129-category = `DC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Graphic Card: Gladiator MX, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1601.jpg`.
    temp129-price = `900`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `5.3`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `25`.
    temp129-dimensiondepth = `31.7`.
    temp129-dimensionheight = `40.2`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1600`.
    temp129-name = `Family PC Basic`.
    temp129-category = `DC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `2,8 Ghz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Graphic Card: Proctra X, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1600.jpg`.
    temp129-price = `600`.
    temp129-currencycode = `EUR`.
    temp129-status = `O`.
    temp129-weight = `4.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `21.4`.
    temp129-dimensiondepth = `29`.
    temp129-dimensionheight = `38`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1119`.
    temp129-name = `Travel Adapter`.
    temp129-category = `AC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Universal Travel Adapter`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1119.jpg`.
    temp129-price = `79`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `88`.
    temp129-weightunit = `G`.
    temp129-dimensionwidth = `2`.
    temp129-dimensiondepth = `3.1`.
    temp129-dimensionheight = `3.9`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-8000`.
    temp129-name = `ITelO FlexTop I4000`.
    temp129-category = `LT`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Notebook with 2,80 GHz dual core, 4 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-8000.jpg`.
    temp129-price = `799`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `4`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `31`.
    temp129-dimensiondepth = `19`.
    temp129-dimensionheight = `3.1`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-8001`.
    temp129-name = `ITelO FlexTop I6300c`.
    temp129-category = `LT`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Notebook with 2,80 GHz dual core, 8 GB DDR3 SDRAM, 500 GB Hard Disc, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-8001.jpg`.
    temp129-price = `799`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `4.2`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `32`.
    temp129-dimensiondepth = `20`.
    temp129-dimensionheight = `3.4`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-8002`.
    temp129-name = `ITelO FlexTop I9100`.
    temp129-category = `LT`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Notebook with 2,80 GHz quad core, 4 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-8002.jpg`.
    temp129-price = `1199`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.5`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `38`.
    temp129-dimensiondepth = `21`.
    temp129-dimensionheight = `4.1`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-8003`.
    temp129-name = `ITelO FlexTop I9800`.
    temp129-category = `LT`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Notebook with 2,80 GHz quad core, 8 GB DDR3 SDRAM, 1000 GB Hard Disc, Windows 8`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-8003.jpg`.
    temp129-price = `1388`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `PF-1000`.
    temp129-name = `Flyer`.
    temp129-category = `AC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Flyer for our product palette`.
    temp129-pictureurl = `sap/ui/demo/mock/images/PF-1000.jpg`.
    temp129-price = `0`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.01`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `46`.
    temp129-dimensiondepth = `30`.
    temp129-dimensionheight = `3`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9999`.
    temp129-name = `Maxi Tablet`.
    temp129-category = `ST`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `10.1-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9999.jpg`.
    temp129-price = `749`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9998`.
    temp129-name = `Smartphone Beta`.
    temp129-category = `ST`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `5 Megapixel Camera, Wi-Fi 802.11 b/g/n, Bluetooth, GPS A-GPS support`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9998.jpg`.
    temp129-price = `699`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.75`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9997`.
    temp129-name = `e-Book Reader ReadMe`.
    temp129-category = `ST`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `6-Inch E Ink Screen, Access To e-book Store, Adjustable Font Styles and Sizes, Stores Up To 1,000 Books`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9997.jpg`.
    temp129-price = `633`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9996`.
    temp129-name = `Tablet Pouch`.
    temp129-category = `AC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Stylish tablet pouch, protects from scratches, color: black`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9996.jpg`.
    temp129-price = `20`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.03`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `25`.
    temp129-dimensiondepth = `40`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9995`.
    temp129-name = `Smartphone Cover`.
    temp129-category = `AC`.
    temp129-suppliername = `Titanium`.
    temp129-shortdescription = `Durable high quality plastic bump-sleeve, lightweight, protects from scratches, rubber coating, multiple colors available, Accurate design and cut-outs for your device, snap-on design`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9995.jpg`.
    temp129-price = `15`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.02`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9994`.
    temp129-name = `Camcorder View`.
    temp129-category = `AC`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `1920x1080 Full HD, image stabilization reduces blur, 27x Optical / 32x Extended Zoom, wide angle Lens, 2.7" wide LCD display`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9994.jpg`.
    temp129-price = `1388`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `27`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9993`.
    temp129-name = `Mini Tablet`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage, 4325 mAh battery (Up to 8 hours of active use)`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9993.jpg`.
    temp129-price = `833`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `3.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9992`.
    temp129-name = `Smartphone Alpha`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9992.jpg`.
    temp129-price = `599`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.75`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-9991`.
    temp129-name = `Smartphone Leather Case`.
    temp129-category = `AC`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `Button Clasp, Quality Material, 100% Leather, compatible with many smartphone models`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-9991.jpg`.
    temp129-price = `25`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.02`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1251`.
    temp129-name = `Astro Laptop 1516`.
    temp129-category = `LT`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `Flexible Laptop with 2,5 GHz Quad Core, 15" HD TN, 16 GB DDR SDRAM, 256 GB SSD, Windows 10 Pro`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1251.jpg`.
    temp129-price = `989`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `4.2`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `30`.
    temp129-dimensiondepth = `18`.
    temp129-dimensionheight = `3`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1252`.
    temp129-name = `Astro Phone 6`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `6 inch 1280x800 HD display (216 ppi), Quad-core processor, 8 GB internal storage (actual formatted capacity will be less), 3050 mAh battery (Up to 8 hours of active use), grey or black`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1252.jpg`.
    temp129-price = `649`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.75`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `8`.
    temp129-dimensiondepth = `6`.
    temp129-dimensionheight = `1.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1253`.
    temp129-name = `Benda Laptop 1408`.
    temp129-category = `LT`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `Flexible Laptop with 2,5 GHz Dual Core, 14" HD+ TN, 8 GB DDR SDRAM, 324 GB SSD, Windows 10 Pro`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1253.jpg`.
    temp129-price = `976`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `4.2`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `30`.
    temp129-dimensiondepth = `18`.
    temp129-dimensionheight = `3`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1254`.
    temp129-name = `Bending Screen 21HD`.
    temp129-category = `FS`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `Optimum Hi-Resolution Widescreen max. 1920 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, D-Sub`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1254.jpg`.
    temp129-price = `250`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `15`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `37`.
    temp129-dimensiondepth = `12`.
    temp129-dimensionheight = `36`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1255`.
    temp129-name = `Broad Screen 22HD`.
    temp129-category = `FS`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `Optimum Hi-Resolution Widescreen max. 2048 x 1080 @ 85Hz, Dot Pitch: 0.27mm, HDMI, D-Sub`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1255.jpg`.
    temp129-price = `270`.
    temp129-currencycode = `EUR`.
    temp129-status = `O`.
    temp129-weight = `16`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `39`.
    temp129-dimensiondepth = `12`.
    temp129-dimensionheight = `38`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1256`.
    temp129-name = `Cerdik Phone 7`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `7 inch 1280x800 HD display (216 ppi), Quad-core processor, 16 GB internal storage (actual formatted capacity will be less), 4325 mAh battery (Up to 8 hours of active use), white or black`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1256.jpg`.
    temp129-price = `549`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `0.75`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `9`.
    temp129-dimensiondepth = `15`.
    temp129-dimensionheight = `1.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1257`.
    temp129-name = `Cepat Tablet 10.5`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `10.5-inch Multitouch HD Screen (1280 x 800), 16GB Internal Memory, Wireless N Wi-Fi; Bluetooth, GPS Enabled, 1GHz Dual-Core Processor`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1257.jpg`.
    temp129-price = `549`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `2.8`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `48`.
    temp129-dimensiondepth = `31`.
    temp129-dimensionheight = `4.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    temp129-productid = `HT-1258`.
    temp129-name = `Cepat Tablet 8`.
    temp129-category = `ST`.
    temp129-suppliername = `Ultrasonic United`.
    temp129-shortdescription = `8-inch Multitouch HD Screen (2000 x 1500) 32GB Internal Memory, Wireless N Wi-Fi, Bluetooth, GPS Enabled, 1.5 GHz Quad-Core Processor`.
    temp129-pictureurl = `sap/ui/demo/mock/images/HT-1258.jpg`.
    temp129-price = `529`.
    temp129-currencycode = `EUR`.
    temp129-status = `A`.
    temp129-weight = `2.5`.
    temp129-weightunit = `KG`.
    temp129-dimensionwidth = `38`.
    temp129-dimensiondepth = `21`.
    temp129-dimensionheight = `3.5`.
    temp129-dimensionunit = `cm`.
    INSERT temp129 INTO TABLE temp128.
    t_all = temp128.

    " Welcome.controller: the three panels read FeaturedProducts by Type, and
    " _selectPromotedItems keeps TWO of the five Promoted rows, drawn at
    " random - drawn here, once per start, as the original draws them once
    CLEAR temp130.
    promoted = temp130.
    LOOP AT t_featured INTO featured.
      " UNASSIGN first - see cart_mirror
      UNASSIGN <featured_product>.
      READ TABLE t_all WITH KEY productid = featured-productid ASSIGNING <featured_product>.
      IF <featured_product> IS NOT ASSIGNED.
        CONTINUE.
      ENDIF.
      CASE featured-type.
        WHEN `Promoted`.
          INSERT row_of( <featured_product> ) INTO TABLE promoted.
        WHEN `Viewed`.
          INSERT row_of( <featured_product> ) INTO TABLE t_viewed.
        WHEN OTHERS.
          INSERT row_of( <featured_product> ) INTO TABLE t_favorite.
      ENDCASE.
    ENDLOOP.

    random = cl_abap_random_int=>create( seed = cl_abap_random=>seed( ) min = 1 max = lines( promoted ) ).
    second = random->get_next( ).
    first = second.
    WHILE first = second.
      first = random->get_next( ).
    ENDWHILE.
    CLEAR temp131.
    temp11 = sy-tabix.
    READ TABLE promoted INDEX first ASSIGNING <temp10>.
    sy-tabix = temp11.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    INSERT <temp10> INTO TABLE temp131.
    temp13 = sy-tabix.
    READ TABLE promoted INDEX second ASSIGNING <temp12>.
    sy-tabix = temp13.
    IF sy-subrc <> 0.
      ASSERT 1 = 0.
    ENDIF.
    INSERT <temp12> INTO TABLE temp131.
    t_promoted = temp131.

    " Welcome.onInit: the carousel opens on one of its four pages, at random
    CASE cl_abap_random_int=>create( seed = cl_abap_random=>seed( ) min = 1 max = 4 )->get_next( ).
      WHEN 1.
        temp133 = `carouselShipping`.
      WHEN 2.
        temp133 = `carouselInviteFriend`.
      WHEN 3.
        temp133 = `carouselTablet`.
      WHEN OTHERS.
        temp133 = `carouselCreditCard`.
    ENDCASE.
    carousel_page = temp133.

    " the categoryList's own sorter
    SORT t_categories BY categoryname AS TEXT.

    " Category._loadSuppliers: every supplier of the catalogue once, sorted -
    " the Supplier items of the filter dialog
    LOOP AT t_all INTO product.
      READ TABLE t_suppliers WITH KEY suppliername = product-suppliername TRANSPORTING NO FIELDS.
      temp134 = sy-subrc.
      IF NOT temp134 = 0.
        CLEAR temp135.
        temp135-suppliername = product-suppliername.
        INSERT temp135 INTO TABLE t_suppliers.
      ENDIF.
    ENDLOOP.
    SORT t_suppliers BY suppliername.

    " App.controller's appView model, and the route of an empty hash
    layout       = `TwoColumnsMidExpanded`.
    s_route-name = `home`.

    " enum-typed: the UI5 default until a product is shown
    s_prod-status_state = `None`.
    s_cmp1-status_state = `None`.
    s_cmp2-status_state = `None`.

    " what the original's checkout model starts on: SelectedPayment "Credit Card"
    " and SelectedDeliveryMethod "Standard Delivery". Not a cosmetic default - the
    " payment step's branch is an association, and view_display( ) sets it from
    " pay_type on every render, so a user who ACCEPTS the default can leave the
    " step, as the original's goToPaymentStep lets them
    pay_type      = `Credit Card`.
    pay_type_prev = pay_type.
    del_type      = `Standard Delivery`.
    messages_clear( ).

    " the original's LocalStorageModel("SHOPPING_CART", ...) - same storage,
    " same key
    s_storage-type = `local`.
    s_storage-key  = `SHOPPING_CART`.

    " mirror only - the browser's cart has not been read yet, so writing here
    " would put this empty one over it
    cart_mirror( ).

  ENDMETHOD.

ENDCLASS.
