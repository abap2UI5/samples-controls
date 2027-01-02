" @keywords notificationlistgroup notification list group sap.m notificationlistgrouplazyloading vbox messagestrip notificationlist flexitemdata button notificationlistitem
" @summary Notification List Group with lazy loading of the notifications.
" @origin sap.m.sample.NotificationListGroupLazyLoading - https://sdk.openui5.org/entity/sap.m.NotificationListGroup/sample/sap.m.sample.NotificationListGroupLazyLoading (evidence: live 2026-11-15 - part of a collective run; code changed since)
CLASS /z2ui5/cl_smpc_app_520 DEFINITION PUBLIC.

  PUBLIC SECTION.
    INTERFACES /z2ui5/if_app.

    TYPES:
      BEGIN OF ty_s_notification,
        group    TYPE i,
        id       TYPE i,
        title    TYPE string,
        datetime TYPE string,
        priority TYPE string,
      END OF ty_s_notification.
    TYPES ty_t_notification TYPE STANDARD TABLE OF ty_s_notification WITH DEFAULT KEY.

    DATA t_group1 TYPE ty_t_notification.
    DATA t_group2 TYPE ty_t_notification.

  PROTECTED SECTION.
    DATA client TYPE REF TO /z2ui5/if_client.

    METHODS view_display.
    METHODS on_event.
    METHODS group_fill IMPORTING group TYPE i.

  PRIVATE SECTION.
ENDCLASS.


CLASS /z2ui5/cl_smpc_app_520 IMPLEMENTATION.

  METHOD /z2ui5/if_app~main.

    me->client = client.
    IF client->check_on_navigated( ) IS NOT INITIAL.
      view_display( ).
    ELSEIF client->check_on_event( ) IS NOT INITIAL.
      on_event( ).
    ENDIF.

  ENDMETHOD.


  METHOD view_display.

    DATA view TYPE REF TO /z2ui5/cl_ui5_view_builder.
    DATA list TYPE REF TO /z2ui5/cl_ui5_view_builder.
      DATA group LIKE sy-index.
      DATA temp1 TYPE string.
      DATA items LIKE temp1.
      DATA temp2 TYPE string_table.
      DATA temp3 LIKE LINE OF temp2.
      DATA temp4 TYPE string_table.
      DATA temp5 TYPE string_table.
      DATA temp6 TYPE string_table.
      DATA temp7 TYPE string_table.
      DATA temp8 TYPE string_table.
      DATA temp9 LIKE LINE OF temp8.
    view = /z2ui5/cl_ui5_view_builder=>factory( ).

    list = view->ele( n = `View` ns = `mvc`
        )->a( n = `xmlns:mvc` v = `sap.ui.core.mvc`
        )->a( n = `xmlns`     v = `sap.m`
        )->a( n = `class`     v = `sapUiBodyBackground sapContrastPlus`

        )->ele( `VBox`
            )->a( n = `class` v = `sapUiSmallMargin`

            )->tag( `MessageStrip`
                )->a( n = `enableFormattedText` v = `true`
                )->a( n = `text`                v = `Deprecated as of version 1.153. Use the UI5 Web Components' notifications instead, which are UXC-compliant and can be integrated using ui5-tooling-modules. ` &&
                                                    `See <a href="https://ui5.sap.com/#/topic/1c80793df5bb424091954697fc0b2828" target="_blank">Using Web Components</a> and the ` &&
                                                    `<a href="https://github.com/SAP-samples/uxc-integration" target="_blank">UXC integration sample</a>.`
                )->a( n = `type`                v = `Warning`
                )->a( n = `showIcon`            v = `true`
                )->a( n = `class`               v = `sapUiSmallMarginBottom`

            )->ele( `NotificationList`
                " id added: oList.removeItem( oGroup ) needs a target for the wire
                )->a( n = `id`    v = `notificationList`
                )->a( n = `class` v = `sapContrast sapContrastPlus` ).

    list->ele( `layoutData`
        )->tag( `FlexItemData`
            )->a( n = `maxWidth` v = `600px` ).

    " the two groups are identical in the original and differ only in the table
    " their lazily loaded items land in
    DO 2 TIMES.
      group = sy-index.
      IF group = 1.
        temp1 = client->_bind( t_group1 ).
      ELSE.
        temp1 = client->_bind( t_group2 ).
      ENDIF.
      items = temp1.

      CLEAR temp2.
      temp3 = |{ group }|.
      INSERT temp3 INTO TABLE temp2.
      INSERT `${$parameters>/collapsed} ? 'collapsed' : 'expanded'` INTO TABLE temp2.
      CLEAR temp4.
      INSERT `notificationList` INTO TABLE temp4.
      INSERT `removeItem` INTO TABLE temp4.
      INSERT `$event.getSource().getId()` INTO TABLE temp4.
      CLEAR temp5.
      INSERT `MESSAGE_TOAST` INTO TABLE temp5.
      INSERT `show` INTO TABLE temp5.
      INSERT `Item Closed: {0}` INTO TABLE temp5.
      INSERT `$event.getSource().toString()` INTO TABLE temp5.
      CLEAR temp6.
      INSERT `MESSAGE_TOAST` INTO TABLE temp6.
      INSERT `show` INTO TABLE temp6.
      INSERT `Accept Button Pressed` INTO TABLE temp6.
      CLEAR temp7.
      INSERT `MESSAGE_TOAST` INTO TABLE temp7.
      INSERT `show` INTO TABLE temp7.
      INSERT `Reject Button Pressed` INTO TABLE temp7.
      CLEAR temp8.
      temp9 = |{ group }|.
      INSERT temp9 INTO TABLE temp8.
      INSERT `${ID}` INTO TABLE temp8.
      INSERT `$event.getSource().toString()` INTO TABLE temp8.
      list->ele( `NotificationListGroup`
          )->a( n = `title`                         v = `3 messages. They will be lazy loaded when 'Expand' button is pressed.`
          )->a( n = `showCloseButton`               v = `true`
          )->a( n = `showItemsCounter`              v = `false`
          )->a( n = `collapsed`                     v = `true`
          " onToggleCollapse fills the group the first time it is expanded
          " The collapsed flag travels as a STRING TOKEN, not as the raw boolean:
          " a JSON boolean t_arg is normalised to X/space by ajson on a real
          " system, but reaches the transpiled backend verbatim as 'true'/'false'
          " - and 'false' is not INITIAL, so the group was never filled there
          " (e2e-caught 2026-08-22, the app 421 idiom).
          )->a( n = `onCollapse`                    v = client->_event( val   = `TOGGLE_COLLAPSE`
                                                                        t_arg = temp2 )
          " the group shares onItemClose: it leaves the list and the toast shows the
          " control's own string form - two client actions on one event, chained with ';'
          )->a( n = `close`                         v = client->follow_up_action( val   = client->cs_event-control_by_id
                                                                                  t_arg = temp4 ) && `; ` &&
                                                        client->follow_up_action( val   = client->cs_event-control_global
                                                                                  t_arg = temp5 )
          )->a( n = `showEmptyGroup`                v = `true`
          )->a( n = `enableCollapseButtonWhenEmpty` v = `true`
          )->a( n = `items`                         v = items

          )->ele( `buttons`
              )->tag( `Button`
                  )->a( n = `text`  v = `Accept All`
                  )->a( n = `press` v = client->follow_up_action( val   = client->cs_event-control_global
                                                                  t_arg = temp6 )
              )->tag( `Button`
                  )->a( n = `text`  v = `Reject All`
                  )->a( n = `press` v = client->follow_up_action( val   = client->cs_event-control_global
                                                                  t_arg = temp7 )
              )->tag( `Button`
                  )->a( n = `text`  v = `Get items count`
                  )->a( n = `press` v = client->_event( val = `ITEMS_COUNT` arg = |{ group }| )

          )->end(

          )->tag( `NotificationListItem`
              )->a( n = `title`           v = `{TITLE}`
              " _addItemsToGroup creates each item with unread: true; ListItemBase
              " defaults it to false, so without this every notification renders read
              )->a( n = `unread`          v = `true`
              )->a( n = `showCloseButton` v = `true`
              )->a( n = `datetime`        v = `{DATETIME}`
              )->a( n = `priority`        v = `{= ${PRIORITY} || 'None' }`
              )->a( n = `close`           v = client->_event( val   = `ITEM_CLOSE`
                                                              t_arg = temp8 )

      )->end( ).
    ENDDO.

    client->view_display( view->stringify( ) ).

  ENDMETHOD.


  METHOD on_event.

    DATA temp4 TYPE i.
    DATA group LIKE temp4.
        DATA temp5 TYPE i.
        DATA count LIKE temp5.
        DATA temp6 TYPE i.
        DATA del_id LIKE temp6.
    temp4 = client->get_event_arg( ).
    group = temp4.

    CASE client->get_event( ).

      WHEN `TOGGLE_COLLAPSE`.
        " the group is filled the first time it is EXPANDED
        IF client->get_event_arg( 2 ) = `expanded`.
          group_fill( group ).
        ENDIF.

      WHEN `ITEMS_COUNT`.
        IF group = 1.
          temp5 = lines( t_group1 ).
        ELSE.
          temp5 = lines( t_group2 ).
        ENDIF.
        count = temp5.
        client->message_toast_display( |Number of items in group: { count }| ).

      WHEN `ITEM_CLOSE`.
        temp6 = client->get_event_arg( 2 ).
        del_id = temp6.
        IF group = 1.
          DELETE t_group1 WHERE id = del_id.
        ELSE.
          DELETE t_group2 WHERE id = del_id.
        ENDIF.
        " the original concatenates the control itself, not its title
        client->message_toast_display( |Item Closed: { client->get_event_arg( 3 ) }| ).

    ENDCASE.

  ENDMETHOD.


  METHOD group_fill.

    " _addItemsToGroup adds three notifications with RANDOM title, time and
    " priority; a backend cannot repeat a client-side random draw, so the port
    " walks the same three lists in order
    DATA temp7 TYPE string_table.
    DATA titles LIKE temp7.
    DATA temp9 TYPE string_table.
    DATA times LIKE temp9.
    DATA temp11 TYPE string_table.
    DATA priorities LIKE temp11.
      DATA index LIKE sy-index.
      DATA temp13 TYPE ty_s_notification.
      FIELD-SYMBOLS <temp6> LIKE LINE OF titles.
      DATA temp8 LIKE sy-tabix.
      FIELD-SYMBOLS <temp9> LIKE LINE OF times.
      DATA temp10 LIKE sy-tabix.
      FIELD-SYMBOLS <temp11> LIKE LINE OF priorities.
      DATA temp12 LIKE sy-tabix.
      DATA item LIKE temp13.
    CLEAR temp7.
    INSERT `New order request` INTO TABLE temp7.
    INSERT `Your vacation has been approved` INTO TABLE temp7.
    INSERT `New transaction in queue` INTO TABLE temp7.
    INSERT `A new request awaits your action` INTO TABLE temp7.
    titles = temp7.
    CLEAR temp9.
    INSERT `3 days` INTO TABLE temp9.
    INSERT `5 minutes` INTO TABLE temp9.
    INSERT `1 hour` INTO TABLE temp9.
    times = temp9.
    CLEAR temp11.
    INSERT `None` INTO TABLE temp11.
    INSERT `Low` INTO TABLE temp11.
    INSERT `Medium` INTO TABLE temp11.
    INSERT `High` INTO TABLE temp11.
    priorities = temp11.

    IF group = 1 AND t_group1 IS NOT INITIAL.
      RETURN.
    ENDIF.
    IF group = 2 AND t_group2 IS NOT INITIAL.
      RETURN.
    ENDIF.

    DO 3 TIMES.
      index = sy-index.
      CLEAR temp13.
      temp13-group = group.
      temp13-id = index.
      temp8 = sy-tabix.
      READ TABLE titles INDEX index MOD 4 + 1 ASSIGNING <temp6>.
      sy-tabix = temp8.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp13-title = <temp6>.
      temp10 = sy-tabix.
      READ TABLE times INDEX index MOD 3 + 1 ASSIGNING <temp9>.
      sy-tabix = temp10.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp13-datetime = <temp9>.
      temp12 = sy-tabix.
      READ TABLE priorities INDEX index MOD 4 + 1 ASSIGNING <temp11>.
      sy-tabix = temp12.
      IF sy-subrc <> 0.
        ASSERT 1 = 0.
      ENDIF.
      temp13-priority = <temp11>.
      item = temp13.
      IF group = 1.
        INSERT item INTO TABLE t_group1.
      ELSE.
        INSERT item INTO TABLE t_group2.
      ENDIF.
    ENDDO.

  ENDMETHOD.

ENDCLASS.
